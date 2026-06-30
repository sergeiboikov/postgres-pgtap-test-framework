#!/bin/bash
# Runs unit tests in external DB mode using docker-compose_external.yml.
# The script:
# 1) parses CLI flags,
# 2) loads variables from external.env,
# 3) validates LB_PRJ_*_PATH project variables from UPDATE_PROJECT_VARS in env,
# 4) runs Liquibase update and then runs tests.
#
# Expected output:
# - stdout/stderr: test runner logs (with or without coverage).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
source "$SCRIPT_DIR/lib/project_env_common.sh"

print_usage() {
  cat <<'EOF'
Usage:
  ./test_process_external.sh [--with-coverage] [--unit-tests=PATH,...] [--help]

Options:
  --with-coverage   Run tests with coverage inside external mode. Not used together with --unit-tests.
  --unit-tests=LIST Comma-separated paths relative to source/functions/. Not used together with --with-coverage.
                    Example: lab/update_quality/test__when_update_quality_for_aged_brie_then_quality_increases.sql
  --help, -h        Show this help message.
EOF
}

with_coverage=false
unit_tests=""
for arg in "$@"; do
  case "$arg" in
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
      echo "Unknown argument: $arg"
      print_usage
      exit 1
      ;;
  esac
done

if [ -n "$unit_tests" ] && [ "$with_coverage" = true ]; then
  echo "--unit-tests is not used together with --with-coverage" >&2
  print_usage >&2
  exit 1
fi

UNIT_TEST_ROOT="$(cd "$SCRIPT_DIR/.." && pwd -P)"
ENV_FILE="$UNIT_TEST_ROOT/external.env"

if [ ! -f "$ENV_FILE" ]; then
  echo "Error: external.env not found at $ENV_FILE" >&2
  print_usage >&2
  exit 1
fi

set -a
source "$ENV_FILE"
set +a

update_prj_vars=()
project_env_parse_list UPDATE_PROJECT_VARS update_prj_vars
project_env_absolutize_path_vars update_prj_vars

selected_project_dirs=()
project_env_collect_targets update_prj_vars selected_project_dirs UPDATE_PROJECT_VARS

liquibase_args=("${selected_project_dirs[@]}")
MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' docker compose -f "$SCRIPT_DIR/../docker-compose_external.yml" run --rm --no-deps unit-test-liquibase "${liquibase_args[@]}"

if [ "$with_coverage" = true ]; then
  MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' docker compose -f "$SCRIPT_DIR/../docker-compose_external.yml" run --rm --no-deps unit-test-source bash "../source/run_all_tests_with_coverage.sh"
else
  test_args=()
  if [ -n "$unit_tests" ]; then
    test_args+=("--unit-tests=$unit_tests")
  fi
  MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' docker compose -f "$SCRIPT_DIR/../docker-compose_external.yml" run --rm --no-deps unit-test-source sh "../source/run_all_tests.sh" "${test_args[@]}"
fi

echo "Test process completed."
