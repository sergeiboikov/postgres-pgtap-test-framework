#!/bin/bash
# Runs Liquibase update for provided project directories.
# The script:
# 1) parses optional --skip-db-update flag,
# 2) resolves DB_IMAGE_VERSION to db semantic version for params.xml,
# 3) temporarily updates __VERSION__ placeholders in params.xml files,
# 4) executes Liquibase update per project and writes logs to liquibase_log.txt,
# 5) restores original params.xml files on exit.
#
# Expected output:
# - stdout/stderr: progress logs and Liquibase execution output.
set -euo pipefail

LOG_FILE="${LOG_FILE:-/liquibase/logs/liquibase_log.txt}"
if [[ "$LOG_FILE" != /* ]]; then
  LOG_FILE="/liquibase/logs/$(basename "$LOG_FILE")"
fi
mkdir -p "$(dirname "$LOG_FILE")"
: > "$LOG_FILE"

params_backups=()
restore_params_files() {
  for item in "${params_backups[@]:-}"; do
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
    : "${DB_IMAGE_VERSION:?DB_IMAGE_VERSION is not set}"

    raw_version="${DB_IMAGE_VERSION#p}"
    if [[ "$raw_version" =~ ^([0-9]+)\.([0-9]+)$ ]]; then
        db_version="${BASH_REMATCH[1]}.${BASH_REMATCH[2]}.0.0"
    else
        echo "Unsupported DB_IMAGE_VERSION format: ${DB_IMAGE_VERSION}. Expected format: p<major>.<minor>" | tee -a "$LOG_FILE"
        exit 1
    fi

    params_file="${project_dir}/params.xml"
    if [ -f "$params_file" ]; then
        params_backup_file="$(mktemp)"
        cp "$params_file" "$params_backup_file"
        params_backups+=("${params_file}::${params_backup_file}")

        sed -i "s|__VERSION__|${db_version}|g" "$params_file"
        echo "Resolved DB version ${DB_IMAGE_VERSION} -> ${db_version}" | tee -a "$LOG_FILE"
    else
        echo "params.xml was not found: ${params_file}. Skip params.xml update." | tee -a "$LOG_FILE"
    fi

    echo "${JAVA_OPTS:-}"
    echo "=== Liquibase update: $project_dir ===" | tee -a "$LOG_FILE"
    (
      cd "$project_dir"

      liquibase_args=(
        --url="${LB_URL}"
        --username="${LB_USER}"
        --password="${LB_PASSWORD}"
      )

      if [ -f "liquibase.properties" ]; then
        change_log_file="$(sed -nE 's/^[[:space:]]*changeLogFile[[:space:]]*[:=][[:space:]]*(.+)[[:space:]]*$/\1/p' liquibase.properties | sed -n '1p')"
        change_log_file="${change_log_file//$'\r'/}"
        liquibase_args+=(--defaultsFile="liquibase.properties")
      fi

      if [ -z "${change_log_file:-}" ]; then
        echo "Unable to resolve changeLogFile for ${project_dir}" >&2
        exit 1
      fi
      liquibase_args+=(--changeLogFile="${change_log_file}")

      liquibase "${liquibase_args[@]}" update
    ) 2>&1 | tee -a "$LOG_FILE"
done
