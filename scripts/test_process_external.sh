#!/bin/bash
# Runs unit tests in external DB mode using docker-compose_external.yml.
# The script:
# 1) parses CLI flags,
# 2) loads variables from external.env when present,
# 3) validates LB_PRJ_*_PATH project variables from UPDATE_PROJECT_VARS in env,
# 4) runs Liquibase update (unless skipped) and then runs tests.
#
# Expected output:
# - stdout/stderr: test runner logs (with or without coverage).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
source "$SCRIPT_DIR/lib/project_env_common.sh"

print_usage() {
  cat <<'EOF'
Usage:
  ./test_process_external.sh [--with-coverage] [--skip-db-update] [--help]

Options:
  --with-coverage   Run tests with coverage inside external mode.
  --skip-db-update  Skip Liquibase DB update from the current branch before tests.
  --help, -h        Show this help message.
EOF
}

with_coverage=false
skip_db_update=false
for arg in "$@"; do
  case "$arg" in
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
      echo "Unknown argument: $arg"
      print_usage
      exit 1
      ;;
  esac
done

if [ -f "$SCRIPT_DIR/../external.env" ]; then
  set -a
  source "$SCRIPT_DIR/../external.env"
  set +a
fi

update_prj_vars=()
project_env_parse_list UPDATE_PROJECT_VARS update_prj_vars
project_env_absolutize_path_vars update_prj_vars

selected_project_dirs=()
project_env_collect_targets update_prj_vars selected_project_dirs UPDATE_PROJECT_VARS

liquibase_args=("${selected_project_dirs[@]}")
if [ "$skip_db_update" = true ]; then
  liquibase_args+=("--skip-db-update")
fi
MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' docker compose -f "$SCRIPT_DIR/../docker-compose_external.yml" run --rm --no-deps unit-test-liquibase "${liquibase_args[@]}"

if [ "$with_coverage" = true ]; then
  MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' docker compose -f "$SCRIPT_DIR/../docker-compose_external.yml" run --rm --no-deps unit-test-source sh "../source/run_all_tests_with_coverage.sh"
else
  MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' docker compose -f "$SCRIPT_DIR/../docker-compose_external.yml" run --rm --no-deps unit-test-source sh "../source/run_all_tests.sh"
fi

echo "Test process completed."
