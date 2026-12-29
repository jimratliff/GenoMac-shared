#!/usr/bin/env zsh

# Assumes that jq has been installed.

function parse_and_validate_json_2_tuple_of_nonempty_strings() {
  # Validate a JSON-encoded two-tuple of nonempty strings and return its
  # elements in the zsh array reply.
  #
  # Usage:
  #   parse_and_validate_json_2_tuple_of_nonempty_strings "$tuple"
  #   local first="${reply[1]}"
  #   local second="${reply[2]}"

  report_start_phase_standard

  local tuple="$1"

  reply=()

  if ! jq -e '
    type == "array"
    and length == 2
    and all(.[];
      type == "string" and length > 0
    )
  ' <<<"$tuple" >/dev/null
  then
    report_fail "Invalid JSON two-tuple of nonempty strings: $tuple"
    return 1
  fi

  reply=(
    "$(jq -r '.[0]' <<<"$tuple")"
    "$(jq -r '.[1]' <<<"$tuple")"
  )

  report_end_phase_standard
}

function get_array_from_json_lines_file() {
  # Read successive JSON values from a JSON Lines file, returning each as a compact JSON
  # value in the zsh array reply.
  #
  # Skips leading comments and blank lines, then passes the rest unchanged to jq.
  #
  # Conventionally, each value occupies one line in the input file. Blank lines are accepted.
  # The parser also accepts values separated by other JSON whitespace
  #
  # Usage:
  #   get_array_from_json_lines_file "$input_file"
  #   local -a tuples=("${reply[@]}")

  report_start_phase_standard

  local file_to_read="$1"
  local output

  reply=()

  # Reads JSON from file, compacts it (removes pretty-printing whitespace).
  # Skips leading comments and blank lines, then passes the rest unchanged to jq.
  output="$(
    awk '
      !started && /^[[:space:]]*(#|$)/ { next }
      { started = 1; print }
    ' "$file_to_read" | jq -c '.'
  )"

  # Assign output to reply array, which is available to the calling function
  if [[ -n "$output" ]]; then
    reply=("${(@f)output}")
  fi

  report_end_phase_standard
}

function populate_associative_array_from_json_object_of_scalars() {
	# Populate a shell associative array from a JSON object selected by jq.
	#
	# Purpose:
	#   Given:
	#     (1) a JSON string,
	#     (2) a jq path that resolves to a JSON object,
	#     (3) the name of a target associative array,
	#   populate that associative array with the key/value pairs from the JSON object.
	#
	# Expected JSON shape at jq_path:
	#   The jq path must resolve to a JSON object whose entries are simple scalar values,
	#   e.g.
	#     {
	#       "personal": "personal_volume",
	#       "work": "work_volume"
	#     }
	#
	# Arguments:
	#   $1  json_input
	#       The full JSON document as a string.
	#
	#   $2  jq_path
	#       A jq expression identifying the object to read from within json_input,
	#       e.g. '.user_spawn_config.volume_key_from_user_class'
	#
	#   $3  target_array_name
	#       The name of the associative array to populate,
	#       e.g. 'volume_key_from_user_class'
  #
  #   The target array should already be declared as an associative array by the caller:
  #   local -A volume_name_from_user_class
	#
	# Behavior:
	#   - Clears any existing contents of the target associative array.
	#   - Re-populates it from the JSON object at jq_path.
	#   - Returns 0 on success, 1 on failure.
	#
	# Notes:
	#   - The target array is accessed by name via a zsh nameref (typeset -n).
	#   - The jq path should resolve to an object, not an array or scalar.
	#   - This function assumes jq is installed and available.

  report_start_phase_standard

  local json_input="${1:?MISSING json_input}"
  local jq_path="${2:?MISSING jq_path}"
  local target_array_name="${3:?MISSING target_array_name}"

  local key
  local value

  # Prevent code injection through eval below.
  if [[ ! "$target_array_name" == [A-Za-z_][A-Za-z0-9_]* ]]; then
    report_fail "Invalid associative array name: '$target_array_name'"
    return 1
  fi

  # Require that the caller already declared the target as an associative array.
  if [[ "${(tP)target_array_name}" != *association* ]]; then
    report_fail "Target '$target_array_name' is not an associative array."
    return 1
  fi

  local entries_tsv
  entries_tsv="$(
    jq -r "
      ${jq_path}
      | to_entries[]
      | [.key, (.value | tostring)]
      | @tsv
    " <<<"$json_input"
  )" || {
    report_fail "Failed to populate associative array '$target_array_name' from JSON path '$jq_path'."
    return 1
  }

  # Clear the target only after parsing succeeds.
  eval "${target_array_name}=()"

  if [[ -n "$entries_tsv" ]]; then
    while IFS=$'\t' read -r key value; do
      eval "${target_array_name}[${(q)key}]=${(q)value}"
    done <<<"$entries_tsv"
  fi

  report_end_phase_standard
}

function populate_associative_array_from_json_object_of_string_arrays() {
  # Populates an existing Zsh associative array from a JSON object whose values are arrays of strings.
  #
  # Example JSON shape:
  #   {
  #     "work": ["dropbox", "sync_com"],
  #     "personal": ["dropbox"]
  #   }
  #
  # Stores each array value as compact JSON:
  #   target_array[work]='["dropbox","sync_com"]'
  #
  # Arguments:
  #   $1  json_input
  #   $2  jq_path
  #   $3  target_array_name
  #
  # The target array must already be declared as an associative array:
  #   typeset -gA user_attributes_from_user_class
  # or:
  #   local -A user_attributes_from_user_class

  report_start_phase_standard

  local json_input="${1:?missing json_input}"
  local jq_path="${2:?missing jq_path}"
  local target_array_name="${3:?missing target_array_name}"

  local key
  local value_json
  local entries_tsv

  # Prevent code injection through eval below.
  if [[ ! "$target_array_name" == [A-Za-z_][A-Za-z0-9_]* ]]; then
    report_fail "Invalid associative array name: '$target_array_name'"
    return 1
  fi

  # Require that the target already be declared as an associative array.
  if [[ "${(tP)target_array_name}" != *association* ]]; then
    report_fail "Target '$target_array_name' is not an associative array."
    return 1
  fi

  # Clear existing contents before repopulating.
  eval "${target_array_name}=()"

  entries_tsv="$(
    jq -r "
      ${jq_path}
      | to_entries[]
      | [
          .key,
          (
            .value
            | if type == \"array\" and all(.[]; type == \"string\") then
                tojson
              else
                error(\"Expected each value at ${jq_path} to be an array of strings\")
              end
          )
        ]
      | @tsv
    " <<<"$json_input"
  )" || {
    report_fail "Failed to read object of string arrays from JSON path '$jq_path'."
    return 1
  }

  if [[ -n "$entries_tsv" ]]; then
    while IFS=$'\t' read -r key value_json; do
      eval "${target_array_name}[${(q)key}]=${(q)value_json}"
    done <<<"$entries_tsv"
  fi

  report_end_phase_standard
}

function jsonpref() {
  # Create or update a JSON object. Keys are literal, including dots.
  # Create missing parent directories and start from {} only if FILE is absent.
  # An existing file must contain exactly one JSON object.
  #   jsonpref write "theme.json" "row_selected" null
  #   jsonpref write "theme.json" "palette" "background" "#e6f0fa"
  #   jsonpref write "theme.json" --dict "menu" "opacity" "100"
  # JSON literals are decoded. Other input is text. Use '"null"' for literal text null.
  # The `--dict` is optional, because it’s also implied by the number of argument.
  local file tmp
  if [[ ${1-} != write ]] || (( $# < 4 || $# > 6 )) ||
     [[ $# == 6 && $3 != --dict ]]; then
    report_fail "Usage: jsonpref write FILE [[--dict] DICTIONARY] KEY VALUE"
    return 1
  fi

  file=${2:A}
  shift 2
  if (( $# == 4 )); then
    shift
  fi
  if [[ -e "$file" || -L "$file" ]]; then
    if [[ ! -f "$file" ]]; then
      report_fail "Expected a regular JSON preferences file: $file"
      return 1
    fi
  elif ! mkdir -p -- "${file:h}"; then
    report_fail "Failed to create preferences directory: ${file:h}"
    return 1
  fi

  # Stage beside the destination for atomic replacement.
  tmp=$(mktemp "$file.XXXXXX") || return 1
  {
    local -a input_options=()
    local input_file="$file"
    if [[ -f "$file" ]]; then
      cp -p "$file" "$tmp" || return 1
    else
      # jq -n supplies null instead of reading a file. New files retain mktemp's mode.
      input_options=(-n)
      input_file=/dev/null
    fi
    if ! jq -es "${input_options[@]}" --args '
      $ARGS.positional[:-1] as $keys |
      $ARGS.positional[-1] as $raw |
      if . == null then {}
      elif length != 1 or (.[0] | type) != "object" then
        error("Expected one JSON object")
      else .[0] end |
      if ($keys | length) == 2 and has($keys[0]) and (.[$keys[0]] | type) != "object" then
        error("Expected an object at " + $keys[0])
      else
        setpath($keys; try ($raw | fromjson) catch $raw)
      end
    ' -- "$@" < "$input_file" > "$tmp" || ! mv -f "$tmp" "$file"; then
      report_fail "Failed to update JSON preferences in $file"
      return 1
    fi
  } always {
    rm -f "$tmp"
  }
}
