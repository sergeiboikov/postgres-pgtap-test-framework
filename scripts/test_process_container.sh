#!/bin/bash
# Runs unit tests in container DB mode using docker-compose_container.yml.
# The script:
# 1) parses CLI flags,
# 2) loads variables from container.env,
# 3) validates configured LB_PRJ_<PROJECT_NAME>_PATH project variables,
# 4) starts and health-checks unit-test-db container,
# 5) runs Liquibase update (unless skipped) and then runs tests.
#
# Expected output:
# - stdout/stderr: DB startup, Liquibase, and test execution logs.
set -euo pipefail

print_usage() {
  cat <<'EOF'
Usage:
  ./test_process_container.sh [--with-coverage] [--skip-db-update] [--help]

Options:
  --with-coverage   Run tests with coverage inside container mode.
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

if [ -f ../container.env ]; then
  set -a
  source ../container.env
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

echo "Start test process (container mode)..."
MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' docker compose -f ../docker-compose_container.yml up -d --force-recreate unit-test-db
for _ in {1..60}; do
  db_health="$(MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' docker inspect --format='{{if .State.Health}}{{.State.Health.Status}}{{else}}no-healthcheck{{end}}' unit-test-db 2>/dev/null || true)"
  if [ "$db_health" = "healthy" ]; then
    break
  fi
  sleep 1
done
if [ "${db_health:-}" != "healthy" ]; then
  echo "DB container is not healthy. Current health: ${db_health:-unknown}"
  exit 1
fi
liquibase_args=("${selected_project_dirs[@]}")
if [ "$skip_db_update" = true ]; then
  liquibase_args+=("--skip-db-update")
fi
MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' docker compose -f ../docker-compose_container.yml run --rm --no-deps unit-test-liquibase "${liquibase_args[@]}"
if [ "$with_coverage" = true ]; then
  MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' docker compose -f ../docker-compose_container.yml run --rm --no-deps unit-test-source sh "../source/run_all_tests_with_coverage.sh"
else
  MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' docker compose -f ../docker-compose_container.yml run --rm --no-deps unit-test-source sh "../source/run_all_tests.sh"
fi

echo "Process completed."
