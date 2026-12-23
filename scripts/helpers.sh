#!/usr/bin/env zsh

# Sources all of this repo’s helper scripts and common (cross-repo) environment variables.
# Intended to be called from 0_initialize_me_second.sh from either GenoMac-system or GenoMac-user.
# Relies on 0_initialize_me_first.sh having already defined source_with_report().

set -euo pipefail

# Prevent multiple sourcing
if [[ -n "${__already_loaded_genomac_shared_helpers_sh:-}" ]]; then return 0; fi
__already_loaded_genomac_shared_helpers_sh=1

# Removing the following export because if causes failure when the genomac-user repo
# is updated by just run-hypervisor, causing inheritance of the exported variable but
# not inheritance of the shell function definitions.
# export __already_loaded_genomac_shared_helpers_sh

# Resolve this script's directory (even if sourced)
# NOTE: There are two methods for specifying the location of GenoMac-shared code:
# - the method employed here, querying the location of this script
# - the GMS_HELPERS_DIR environment variable, which is exported by 0_initialize_me_second.sh
#   which gives the path to the scripts directory of the GenoMac-shared repository as
#   included as a submodule.
this_script_path="${0:A}"
this_script_dir="${this_script_path:h}"

function source_with_report() {
  # Ensures that an error is raised if a `source` of the file in the supplied argument fails.
  #
  # Defining this function here solves a chicken-or-egg problem: We’d like to use the helper
  # safe_source(), but it hasn’t been sourced yet. The current function is not quite as full functional
  # but will do for the initial sourcing of helpers.
  local file="$1"
  source "$file"
  echo "Sourced: $file" >> "$GM_LOG_FILE"
}

# Source each subsidiary helper file, all assumed to reside in same directory as this file
source_with_report "${this_script_dir}/helpers-1password.sh"
source_with_report "${this_script_dir}/helpers-apps.sh"
source_with_report "${this_script_dir}/helpers-compliance.sh"
source_with_report "${this_script_dir}/helpers-copying.sh"
source_with_report "${this_script_dir}/helpers-defaults.sh"
source_with_report "${this_script_dir}/helpers-files.sh"
source_with_report "${this_script_dir}/helpers-finder-aliases.sh"
source_with_report "${this_script_dir}/helpers-git.sh"
source_with_report "${this_script_dir}/helpers-hypervisor.sh"
source_with_report "${this_script_dir}/helpers-interactive.sh"
source_with_report "${this_script_dir}/helpers-json.sh"
source_with_report "${this_script_dir}/helpers-logging.sh"
source_with_report "${this_script_dir}/helpers-mac-and-terminal-environment.sh"
source_with_report "${this_script_dir}/helpers-migrate.sh"
source_with_report "${this_script_dir}/helpers-misc.sh"
source_with_report "${this_script_dir}/helpers-reporting.sh"
source_with_report "${this_script_dir}/helpers-shell-ish.sh"
source_with_report "${this_script_dir}/helpers-state.sh"
source_with_report "${this_script_dir}/helpers-state-xfer-btw-system-user.sh"
source_with_report "${this_script_dir}/helpers-strings.sh"
source_with_report "${this_script_dir}/helpers-strings.sh"
source_with_report "${this_script_dir}/helpers-users.sh"
source_with_report "${this_script_dir}/helpers-web.sh"

# Source common environment variables
# Assumes that assign_common_environment_variables.sh resides in same directory as this file
# Requires set_env_var_if_not_set() from helpers-misc.sh, and thus is sourced after the helpers
source_with_report "${this_script_dir}/assign_common_environment_variables.sh"

function main() {
  # define_colors_and_symbols is defined in scripts/helpers-reporting.sh
  define_colors_and_symbols
}

main
