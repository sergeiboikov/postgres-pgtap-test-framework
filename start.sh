#!/usr/bin/env bash
set -euo pipefail

print_usage() {
  cat <<'EOF'
Usage:
  ./start.sh --mode=container|external [--skip-db-update] [--with-coverage]
  ./start.sh --help

Options:
  --mode=container|external   Test execution mode (required).
  --skip-db-update            Skip Liquibase DB update.
  --with-coverage             Run tests with coverage.
  --help, -h                  Show this help message.
EOF
}

require_file() {
  local file_path="$1"
  if [ ! -f "$file_path" ]; then
    echo "Required script not found: $file_path" >&2
    exit 1
  fi
}

run_script_from_scripts_dir() {
  local script_name="$1"
  shift || true
  (
    cd "$SCRIPTS_DIR"
    bash "./$script_name" "$@"
  )
}

mode=""
with_coverage=false
skip_db_update=false

for arg in "$@"; do
  case "$arg" in
    --mode=container)
      mode="container"
      ;;
    --mode=external)
      mode="external"
      ;;
    --with-coverage)
      with_coverage=true
      ;;
    --skip-db-update)
      skip_db_update=true
      ;;
    --help|-h)
      print_usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $arg" >&2
      print_usage >&2
      exit 1
      ;;
  esac
done

if [ -z "$mode" ]; then
  echo "Missing required argument: --mode=container|external" >&2
  print_usage >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SCRIPTS_DIR="$SCRIPT_DIR/scripts"
container_script="$SCRIPTS_DIR/test_process_container.sh"
external_script="$SCRIPTS_DIR/test_process_external.sh"

case "$mode" in
  external)
    require_file "$external_script"
    echo "Running tests in external mode..."
    external_args=()
    if [ "$skip_db_update" = true ]; then
      external_args+=("--skip-db-update")
    fi
    if [ "$with_coverage" = true ]; then
      external_args+=("--with-coverage")
    fi
    run_script_from_scripts_dir "test_process_external.sh" "${external_args[@]}"
    ;;
  container)
    require_file "$container_script"
    echo "Running tests in container mode..."
    container_args=()
    if [ "$skip_db_update" = true ]; then
      container_args+=("--skip-db-update")
    fi
    if [ "$skip_db_update" = true ]; then
      if [ "$with_coverage" = true ]; then
        container_args+=("--with-coverage")
      fi
      run_script_from_scripts_dir "test_process_container.sh" "${container_args[@]}"
    else
      if [ "$with_coverage" = true ]; then
        container_args+=("--with-coverage")
      fi
      LOG_FILE="/liquibase/logs/update_db_log.txt" run_script_from_scripts_dir "test_process_container.sh" "${container_args[@]}"
    fi
    ;;
esac
