#!/bin/bash
# Runs unit tests in external DB mode using docker-compose_external.yml.
# The script:
# 1) parses CLI flags,
# 2) loads variables from external.env when present,
# 3) runs Liquibase update (unless skipped) and then runs tests,
# 4) optionally enables coverage run.
#
# Expected output:
# - stdout/stderr: test runner logs (with or without coverage).
set -euo pipefail

print_usage() {
  cat <<'EOF'
Usage:
  ./test_process_external.sh [--with-coverage] [--skip-db-update] [--help]

Options:
  --with-coverage   Run tests with coverage inside external mode.
  --skip-db-update  Skip Liquibase DB update step from the current branch.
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

if [ -f ../external.env ]; then
  set -a
  source ../external.env
  set +a
fi

# Subset of DB projects that must be updated before tests.
# Keep here only projects required for the current test run.
UPDATE_PROJECT_VARS=(
  LB_PRJ_LIB_PATH
)

if [ "${#UPDATE_PROJECT_VARS[@]}" -eq 0 ]; then
  echo "UPDATE_PROJECT_VARS is empty. Define at least one LB_PRJ_<PROJECT_NAME>_PATH variable."
  exit 1
fi

selected_project_dirs=()
for var_name in "${UPDATE_PROJECT_VARS[@]}"; do
  if [[ ! "$var_name" =~ ^LB_PRJ_[A-Za-z0-9_]+_PATH$ ]]; then
    echo "Invalid project variable name in UPDATE_PROJECT_VARS: $var_name"
    exit 1
  fi
  if [ -z "${!var_name:-}" ]; then
    echo "Required variable is empty or undefined: $var_name"
    exit 1
  fi
  target_var_name="${var_name%_PATH}_TARGET"
  project_dir="${!target_var_name:-}"
  if [ -z "$project_dir" ]; then
    echo "Required variable is empty or undefined: $target_var_name"
    exit 1
  fi
  selected_project_dirs+=("$project_dir")
done

liquibase_args=("${selected_project_dirs[@]}")
if [ "$skip_db_update" = true ]; then
  liquibase_args+=("--skip-db-update")
fi
LOG_FILE="/liquibase/logs/update_db_log.txt" MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' docker compose -f ../docker-compose_external.yml run --rm --no-deps unit-test-liquibase "${liquibase_args[@]}"

if [ "$with_coverage" = true ]; then
  MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' docker compose -f ../docker-compose_external.yml run --rm --no-deps unit-test-source sh "../source/run_all_tests_with_coverage.sh"
else
  MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' docker compose -f ../docker-compose_external.yml run --rm --no-deps unit-test-source sh "../source/run_all_tests.sh"
fi

echo "Process completed."
