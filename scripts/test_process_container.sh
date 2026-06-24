#!/bin/bash
# Runs unit tests in container DB mode using docker-compose_container.yml.
# The script:
# 1) parses CLI flags,
# 2) loads variables from container.env,
# 3) validates LB_PRJ_*_PATH project variables from UPDATE_PROJECT_VARS in env,
# 4) starts and health-checks unit-test-db container,
# 5) runs Liquibase update (unless skipped) and then runs tests.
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
  ./test_process_container.sh [--env-file=PATH] [--with-coverage] [--skip-db-update] [--unit-tests=test1.sql,test2.sql] [--help]

Options:
  --env-file=PATH   Instance env file (repo root relative). Default: container.env if present.
  --with-coverage   Run tests with coverage inside container mode. Not used together with --unit-tests.
  --skip-db-update  Skip Liquibase DB update step from the current branch.
  --unit-tests=LIST Comma-separated list of unit test files to run. Not used together with --with-coverage.
  --help, -h        Show this help message.
EOF
}

env_file_arg=""
with_coverage=false
skip_db_update=false
unit_tests=""
for arg in "$@"; do
  case "$arg" in
    --env-file=*)
      env_file_arg="${arg#--env-file=}"
      ;;
    --with-coverage)
      with_coverage=true
      ;;
    --skip-db-update)
      skip_db_update=true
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

container_init_paths
container_resolve_env_file "$@"
container_load_env

update_prj_vars=()
project_env_parse_list UPDATE_PROJECT_VARS update_prj_vars
selected_project_dirs=()
project_env_collect_targets update_prj_vars selected_project_dirs UPDATE_PROJECT_VARS

# Create logs directory if doesn't exist
if [ -n "${LOG_DIR:-}" ]; then
  if [[ "$LOG_DIR" == /* ]]; then
    # Unix absolute path (Linux/Mac)
    LOG_DIR_ABS="$LOG_DIR"
    mkdir -p "$LOG_DIR_ABS"
  elif [[ "$LOG_DIR" =~ ^[a-zA-Z]:[/\\] ]]; then
    # Windows absolute path (e.g., c:/path or c:\path)
    cmd.exe //c "mkdir ${LOG_DIR//\//\\} 2>nul || ver >nul"
  elif [[ "$LOG_DIR" =~ ^[a-zA-Z]/ ]]; then
    # Git Bash Windows path (e.g., c/_NSD/GIT/...)
    WIN_PATH="${LOG_DIR:0:1}:${LOG_DIR:1}"
    cmd.exe //c "mkdir ${WIN_PATH//\//\\} 2>nul || ver >nul"
  else
    # Relative path
    mkdir -p "$LOG_DIR"
  fi
else
  mkdir -p logs
fi
export LOG_FILE="/liquibase/logs/update_db_log.txt"

echo "Start test process (container mode, project=$COMPOSE_PROJECT_NAME)..."
container_compose up -d --force-recreate unit-test-db
container_wait_db_healthy

liquibase_args=("${selected_project_dirs[@]}")
if [ "$skip_db_update" = true ]; then
  liquibase_args+=("--skip-db-update")
fi
container_compose run --rm --no-deps unit-test-liquibase "${liquibase_args[@]}"
if [ "$with_coverage" = true ]; then
  container_compose run --rm --no-deps unit-test-source sh "../source/run_all_tests_with_coverage.sh"
else
  test_args=()
  if [ -n "$unit_tests" ]; then
    test_args+=("--unit-tests=$unit_tests")
  fi
  container_compose run --rm --no-deps unit-test-source sh "../source/run_all_tests.sh" "${test_args[@]}"
fi

echo "Test process completed."
