#!/bin/bash
# Resyncs DB container from clean git worktrees for DB_IMAGE_VERSION.
# The script:
# 1) resolves env file (--env-file or container.env),
# 2) iterates LB_PRJ_*_PATH variables from RESET_PROJECT_VARS in env,
# 3) recreates detached worktrees from origin/$DB_IMAGE_VERSION,
# 4) prints updated `export LB_PRJ_*_PATH=...` lines for caller `eval`,
# 5) runs Liquibase in docker-compose_container.yml.
#
# Expected output:
# - stdout: export commands with synced paths.
# - stderr: progress logs and Liquibase output.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
source "$SCRIPT_DIR/lib/project_env_common.sh"
source "$SCRIPT_DIR/lib/container_compose.sh"

container_init_paths
container_resolve_env_file "$@"
container_load_env

prj_vars=()
project_env_parse_list RESET_PROJECT_VARS prj_vars
selected_project_dirs=()
project_env_collect_targets prj_vars selected_project_dirs RESET_PROJECT_VARS

: "${UNIT_TEST_PATH:?UNIT_TEST_PATH is required}"
UNIT_TEST_ROOT="$(project_env_resolve_existing_dir "$UNIT_TEST_PATH" || true)"
if [ -z "$UNIT_TEST_ROOT" ]; then
  echo "Path not found for UNIT_TEST_PATH: $UNIT_TEST_PATH" >&2
  exit 1
fi
UNIT_TEST_ROOT="$(cd "$UNIT_TEST_ROOT" && pwd -P)"

ENV_FILE="$UNIT_TEST_ROOT/$COMPOSE_ENV_FILE"
if [ ! -f "$ENV_FILE" ]; then
  echo "Error: env file not found after UNIT_TEST_PATH resolve: $ENV_FILE" >&2
  exit 1
fi

: "${DB_IMAGE_VERSION:?DB_IMAGE_VERSION is required}"

if [[ ! "$DB_IMAGE_VERSION" =~ ^[A-Za-z0-9._/-]+$ ]] || [[ "$DB_IMAGE_VERSION" == -* ]] || [[ "$DB_IMAGE_VERSION" == *..* ]]; then
  echo "Invalid DB_IMAGE_VERSION: $DB_IMAGE_VERSION" >&2
  exit 1
fi

worktrees_base="$UNIT_TEST_ROOT/.gitlab_worktrees"
mkdir -p "$worktrees_base"
worktrees_base="$(cd "$worktrees_base" && pwd -P)"

declare -A repo_to_wt=()
declare -A wt_to_repo=()
declare -a created_worktrees=()

cleanup_on_error() {
  local exit_code=$?
  if [ "$exit_code" -ne 0 ]; then
    for wt_path in "${created_worktrees[@]}"; do
      repo_path="${wt_to_repo[$wt_path]:-}"
      if [ -n "$repo_path" ]; then
        git -C "$repo_path" worktree remove --force "$wt_path" >/dev/null 2>&1 || true
      fi
      rm -rf "$wt_path"
    done
  fi
  exit "$exit_code"
}
trap cleanup_on_error EXIT

for var_name in "${prj_vars[@]}"; do
  project_src="${!var_name}"
  if [ -z "$project_src" ]; then
    echo "$var_name is empty" >&2
    exit 1
  fi
  project_src_resolved="$(project_env_resolve_existing_dir "$project_src" || true)"
  if [ -z "$project_src_resolved" ]; then
    echo "Path not found for $var_name: $project_src" >&2
    exit 1
  fi
  project_src="$project_src_resolved"

  project_abs="$(cd "$project_src" && pwd -P)"
  repo_root="$(git -C "$project_abs" rev-parse --show-toplevel 2>/dev/null || true)"
  if [ -z "$repo_root" ]; then
    echo "Not in git repo: $project_abs" >&2
    exit 1
  fi
  repo_abs="$(cd "$repo_root" && pwd -P)"

  rel_path="${project_abs#"$repo_abs"/}"
  if [ "$project_abs" = "$repo_abs" ]; then
    rel_path="."
  fi

  if [ -z "${repo_to_wt[$repo_abs]:-}" ]; then
    repo_name="$(basename "$repo_abs")"
    safe_branch="${DB_IMAGE_VERSION//\//__}"
    wt_path="$worktrees_base/${repo_name}__${safe_branch}"

    find "$repo_abs/.git" -name "*.lock" -type f -delete 2>/dev/null || true
    if ! git -C "$repo_abs" fetch --prune --no-optional-locks origin 2>/dev/null; then
      git -C "$repo_abs" fetch --prune origin
    fi
    if ! git -C "$repo_abs" show-ref --verify --quiet "refs/remotes/origin/$DB_IMAGE_VERSION"; then
      echo "Remote branch origin/$DB_IMAGE_VERSION not found for repo $repo_abs" >&2
      exit 1
    fi

    git -C "$repo_abs" worktree remove --force "$wt_path" >/dev/null 2>&1 || true
    rm -rf "$wt_path"
    git -C "$repo_abs" worktree add --force --detach "$wt_path" "origin/$DB_IMAGE_VERSION" >/dev/null

    repo_to_wt["$repo_abs"]="$wt_path"
    wt_to_repo["$wt_path"]="$repo_abs"
    created_worktrees+=("$wt_path")
  fi

  wt_repo="${repo_to_wt[$repo_abs]}"
  synced_path="$wt_repo"
  if [ "$rel_path" != "." ]; then
    synced_path="$wt_repo/$rel_path"
  fi

  if [ ! -d "$synced_path" ]; then
    echo "Synced path missing: $synced_path" >&2
    exit 1
  fi

  echo "export $var_name=$synced_path"
  export "$var_name=$synced_path"

done

if [ -n "${LOG_DIR:-}" ]; then
  if [[ "$LOG_DIR" == /* ]]; then
    LOG_DIR_ABS="$LOG_DIR"
  else
    LOG_DIR_ABS="/$LOG_DIR"
  fi
  mkdir -p "$LOG_DIR_ABS"
else
  mkdir -p logs
fi
export LOG_FILE="/liquibase/logs/reset_db_log.txt"

echo "Running Liquibase update from release branches..." >&2
container_compose down --rmi all unit-test-db >/dev/null 2>&1 || true
container_compose up -d --force-recreate --renew-anon-volumes unit-test-db >&2
container_wait_db_healthy "after reset"
container_compose run --rm --no-deps unit-test-liquibase "${selected_project_dirs[@]}" >&2
echo "Liquibase update from release branches completed." >&2

trap - EXIT
