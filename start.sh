#!/bin/bash
set -euo pipefail

print_usage() {
  cat <<'EOF'
Usage:
  ./start.sh --mode=container|external [--with-coverage] [--unit-tests=PATH,...]
  ./start.sh --help

Options:
  --mode=container|external   Test execution mode (required).
  --with-coverage             Run tests with coverage. Not used together with --unit-tests.
  --unit-tests=LIST           Comma-separated paths relative to source/functions/. If omitted, all *.sql files are executed. Not used together with --with-coverage.
                              Example: lab/update_quality/test__when_update_quality_for_aged_brie_then_quality_increases.sql
                              Multiple: lab/update_quality/test__when_update_quality_for_aged_brie_then_quality_increases.sql,lab/update_quality/test__when_update_quality_for_any_item_then_quality_never_negative.sql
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
unit_tests=""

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
    --unit-tests=*)
      unit_tests="${arg#--unit-tests=}"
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

if [ -n "$unit_tests" ] && [ "$with_coverage" = true ]; then
  echo "--unit-tests is not used together with --with-coverage" >&2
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
    if [ "$with_coverage" = true ]; then
      external_args+=("--with-coverage")
    fi
    if [ -n "$unit_tests" ]; then
      external_args+=("--unit-tests=$unit_tests")
    fi
    run_script_from_scripts_dir "test_process_external.sh" "${external_args[@]}"
    ;;
  container)
    require_file "$container_script"
    echo "Running tests in container mode..."
    container_args=()
    if [ -n "$unit_tests" ]; then
      container_args+=("--unit-tests=$unit_tests")
    fi
    if [ "$with_coverage" = true ]; then
      container_args+=("--with-coverage")
    fi
    run_script_from_scripts_dir "test_process_container.sh" "${container_args[@]}"
    ;;
esac
