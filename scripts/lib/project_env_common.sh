#!/bin/bash
# Shared parsing and validation for LB_PRJ_* project lists from env files.
set -euo pipefail

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  echo "This file must be sourced, not executed." >&2
  exit 1
fi

# Reads a comma-separated list of LB_PRJ_*_PATH variable names from the named env var.
project_env_parse_list() {
  local list_env_name="$1"
  local -n _out_array="$2"
  local raw="${!list_env_name:-}"

  _out_array=()
  if [ -z "$raw" ]; then
    echo "$list_env_name is empty or unset. Define at least one LB_PRJ_<PROJECT_NAME>_PATH variable." >&2
    return 1
  fi

  local IFS=','
  local -a parts=()
  read -r -a parts <<< "$raw"

  local token trimmed
  for token in "${parts[@]}"; do
    trimmed="${token#"${token%%[![:space:]]*}"}"
    trimmed="${trimmed%"${trimmed##*[![:space:]]}"}"
    if [ -z "$trimmed" ]; then
      echo "Invalid entry in $list_env_name: empty token (check commas)." >&2
      return 1
    fi
    if [[ ! "$trimmed" =~ ^LB_PRJ_[A-Za-z0-9_]+_PATH$ ]]; then
      echo "Invalid project variable name in $list_env_name: $trimmed" >&2
      return 1
    fi
    _out_array+=("$trimmed")
  done

  if [ "${#_out_array[@]}" -eq 0 ]; then
    echo "$list_env_name is empty. Define at least one LB_PRJ_<PROJECT_NAME>_PATH variable." >&2
    return 1
  fi
}

project_env_collect_targets() {
  local -n _prj_vars="$1"
  local -n _selected_dirs="$2"
  local list_env_name="$3"
  local var_name target_var_name project_dir

  _selected_dirs=()
  for var_name in "${_prj_vars[@]}"; do
    if [ -z "${!var_name:-}" ]; then
      echo "Required variable is empty or undefined: $var_name (from $list_env_name)" >&2
      return 1
    fi
    target_var_name="${var_name%_PATH}_TARGET"
    project_dir="${!target_var_name:-}"
    if [ -z "$project_dir" ]; then
      echo "Required variable is empty or undefined: $target_var_name (from $list_env_name)" >&2
      return 1
    fi
    _selected_dirs+=("$project_dir")
  done
}

# Converts Git Bash paths (d/GIT/...) or Windows paths (D:/GIT/...) to an MSYS-absolute path.
project_env_normalize_host_path() {
  local input_path="$1"
  if [[ "$input_path" =~ ^[A-Za-z]/ ]]; then
    printf '/%s' "$input_path"
  elif [[ "$input_path" =~ ^[A-Za-z]:[/\\] ]]; then
    local drive_letter="${input_path:0:1}"
    local normalized_drive="${drive_letter,}"
    printf '/%s%s' "$normalized_drive" "${input_path:2}"
  else
    printf '%s' "$input_path"
  fi
}

# Resolves a host path to an existing directory (returns MSYS-absolute path).
project_env_resolve_existing_dir() {
  local raw_path="$1"
  local candidate=""

  if [ -z "$raw_path" ]; then
    return 1
  fi

  candidate="$(project_env_normalize_host_path "$raw_path")"
  if [ -d "$candidate" ]; then
    printf '%s\n' "$candidate"
    return 0
  fi

  if [ -d "$raw_path" ]; then
    printf '%s\n' "$raw_path"
    return 0
  fi

  return 1
}

# Exports an absolute canonical path for a *_PATH env variable (required for Docker bind mounts on Windows).
project_env_absolutize_path_var() {
  local var_name="$1"
  local raw_path="${!var_name:-}"
  local resolved_path=""
  local canonical_path=""

  if [ -z "$raw_path" ]; then
    echo "Required variable is empty or undefined: $var_name" >&2
    return 1
  fi

  resolved_path="$(project_env_resolve_existing_dir "$raw_path" || true)"
  if [ -z "$resolved_path" ]; then
    echo "Path not found for $var_name: $raw_path" >&2
    return 1
  fi

  canonical_path="$(cd "$resolved_path" && pwd -P)"
  printf -v "$var_name" '%s' "$canonical_path"
  export "$var_name"
}

project_env_absolutize_path_vars() {
  local -n _path_vars="$1"
  local var_name
  for var_name in "${_path_vars[@]}"; do
    project_env_absolutize_path_var "$var_name"
  done
}

project_env_is_host_absolute_path() {
  local input_path="$1"
  [[ "$input_path" =~ ^[A-Za-z]/ ]] || [[ "$input_path" =~ ^[A-Za-z]:[/\\] ]]
}

# Normalizes paths used in docker-compose_container.yml bind mounts (all LB_PRJ_*_PATH, LOG_DIR, UNIT_TEST_PATH).
project_env_absolutize_container_bind_paths() {
  local var_name

  if [ -n "${UNIT_TEST_PATH:-}" ] && project_env_is_host_absolute_path "$UNIT_TEST_PATH"; then
    project_env_absolutize_path_var UNIT_TEST_PATH
  fi
  if [ -n "${LOG_DIR:-}" ] && project_env_is_host_absolute_path "$LOG_DIR"; then
    project_env_absolutize_path_var LOG_DIR
  fi

  while IFS= read -r var_name; do
    if [ -n "$var_name" ]; then
      project_env_absolutize_path_var "$var_name"
    fi
  done < <(compgen -v | grep -E '^LB_PRJ_.*_PATH$' || true)
}
