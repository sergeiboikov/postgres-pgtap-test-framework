#!/bin/bash
# Shared Docker Compose helpers for container-mode scripts.
set -euo pipefail

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  echo "This file must be sourced, not executed." >&2
  exit 1
fi

container_init_paths() {
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[1]}")" && pwd -P)"
  UNIT_TEST_ROOT="$(cd "$SCRIPT_DIR/.." && pwd -P)"
  COMPOSE_FILE_NAME="docker-compose_container.yml"
}

container_resolve_env_file() {
  local env_file_arg=""
  local arg
  for arg in "$@"; do
    case "$arg" in
      --env-file=*)
        env_file_arg="${arg#--env-file=}"
        ;;
    esac
  done

  if [ -n "$env_file_arg" ]; then
    if [[ "$env_file_arg" = /* ]]; then
      ENV_FILE="$env_file_arg"
      COMPOSE_ENV_FILE="$(basename "$env_file_arg")"
    else
      COMPOSE_ENV_FILE="$env_file_arg"
      ENV_FILE="$UNIT_TEST_ROOT/$env_file_arg"
    fi
  elif [ -f "$UNIT_TEST_ROOT/container.env" ]; then
    COMPOSE_ENV_FILE="container.env"
    ENV_FILE="$UNIT_TEST_ROOT/container.env"
  else
    echo "Error: no --env-file and container.env not found at $UNIT_TEST_ROOT/container.env" >&2
    if declare -F print_usage &>/dev/null; then
      print_usage >&2
    fi
    return 1
  fi

  if [ ! -f "$ENV_FILE" ]; then
    echo "Error: env file not found: $ENV_FILE" >&2
    return 1
  fi
}

container_load_env() {
  local lib_dir
  lib_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

  # shellcheck source=project_env_common.sh
  source "$lib_dir/project_env_common.sh"

  set -a
  source "$ENV_FILE"
  set +a

  : "${COMPOSE_PROJECT_NAME:?COMPOSE_PROJECT_NAME is required in env file}"
  : "${DB_HOST_PORT:?DB_HOST_PORT is required in env file}"

  project_env_absolutize_container_bind_paths
}

container_compose() {
  (
    cd "$UNIT_TEST_ROOT" || exit 1
    MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' docker compose \
      -p "$COMPOSE_PROJECT_NAME" \
      -f "$COMPOSE_FILE_NAME" \
      --env-file "$COMPOSE_ENV_FILE" \
      "$@"
  )
}

container_wait_db_healthy() {
  local context_suffix="${1:-}"
  local db_health=""
  local db_id=""
  local msg="DB container is not healthy"
  if [ -n "$context_suffix" ]; then
    msg="$msg $context_suffix"
  fi

  for _ in {1..60}; do
    db_id="$(container_compose ps -q unit-test-db 2>/dev/null || true)"
    if [ -n "$db_id" ]; then
      db_health="$(MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' docker inspect --format='{{if .State.Health}}{{.State.Health.Status}}{{else}}no-healthcheck{{end}}' "$db_id" 2>/dev/null || true)"
      if [ "$db_health" = "healthy" ]; then
        return 0
      fi
    fi
    sleep 1
  done
  echo "$msg. Current health: ${db_health:-unknown}" >&2
  return 1
}
