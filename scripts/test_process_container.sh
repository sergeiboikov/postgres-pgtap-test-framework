#!/bin/bash
# Runs unit tests in container DB mode using docker-compose_container.yml.
# The script:
# 1) parses CLI flags,
# 2) loads variables from container.env,
# 3) validates LB_PRJ_*_PATH project variables from UPDATE_PROJECT_VARS in env,
# 4) starts and health-checks unit-test-db container,
# 5) runs Liquibase update and then runs tests.
#
# Expected output:
# - stdout/stderr: DB startup, Liquibase, and test execution logs.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

source "$SCRIPT_DIR/lib/project_env_common.sh"
source "$SCRIPT_DIR/lib/container_compose.sh"

print_usage() {
  cat <<'EOF'
Usage:
  ./test_process_container.sh [--with-coverage] [--unit-tests=PATH,...] [--help]

Options:
  --with-coverage   Run tests with coverage inside container mode. Not used together with --unit-tests.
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

container_init_paths
container_resolve_env_file
container_load_env

update_prj_vars=()
project_env_parse_list UPDATE_PROJECT_VARS update_prj_vars
selected_project_dirs=()
project_env_collect_targets update_prj_vars selected_project_dirs UPDATE_PROJECT_VARS

mkdir -p "$UNIT_TEST_ROOT/logs"
chmod a+rwx "$UNIT_TEST_ROOT/logs"
if [ "$with_coverage" = true ]; then
  mkdir -p \
    "$UNIT_TEST_ROOT/piggly/cache" \
    "$UNIT_TEST_ROOT/piggly/reports" \
    "$UNIT_TEST_ROOT/piggly/sonar"
  chmod -R a+rwx "$UNIT_TEST_ROOT/piggly"
fi
export LOG_FILE="/liquibase/logs/update_db_log.txt"

echo "Start test process (container mode)..."
container_compose up -d --force-recreate unit-test-db
container_wait_db_healthy

liquibase_args=("${selected_project_dirs[@]}")
container_compose run --rm --no-deps unit-test-liquibase "${liquibase_args[@]}"
if [ "$with_coverage" = true ]; then
  container_compose run --rm --no-deps unit-test-source bash "../source/run_all_tests_with_coverage.sh"
else
  test_args=()
  if [ -n "$unit_tests" ]; then
    test_args+=("--unit-tests=$unit_tests")
  fi
  container_compose run --rm --no-deps unit-test-source sh "../source/run_all_tests.sh" "${test_args[@]}"
fi

echo "Test process completed."
