#!/bin/bash
# Runs Liquibase update for provided project directories.
# The script:
# 1) parses optional --skip-db-update flag,
# 2) executes Liquibase update per project and writes logs to liquibase_log.txt,
#
# Expected output:
# - stdout/stderr: progress logs and Liquibase execution output.
set -euo pipefail

LOG_FILE="${LOG_FILE:-/liquibase/logs/liquibase_log.txt}"
mkdir -p "$(dirname "$LOG_FILE")"
: > "$LOG_FILE"

params_backups=()
restore_params_files() {
  for item in "${params_backups[@]}"; do
    original_file="${item%%::*}"
    backup_file="${item##*::}"
    if [ -f "$backup_file" ]; then
      cp "$backup_file" "$original_file"
      rm -f "$backup_file"
    fi
  done
}
trap restore_params_files EXIT

skip_db_update=false
project_dirs=()
for arg in "$@"; do
  case "$arg" in
    --skip-db-update)
      skip_db_update=true
      ;;
    *)
      project_dirs+=("$arg")
      ;;
  esac
done

if [ "$skip_db_update" = true ]; then
  echo "Received --skip-db-update. Skip Liquibase update." | tee -a "$LOG_FILE"
  exit 0
fi

for project_dir in "${project_dirs[@]}"; do
    echo "=== Liquibase update: $project_dir ===" | tee -a "$LOG_FILE"
    liquibase \
        --search-path="$project_dir" \
        --defaults-file="$project_dir/liquibase.properties" \
        --url="${LB_URL}" \
        --username="${LB_USER}" \
        --password="${LB_PASSWORD}" \
        --log-level="info" \
        update 2>&1 | tee -a "$LOG_FILE"
done
