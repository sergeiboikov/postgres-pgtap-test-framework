#!/bin/bash
# Runs Liquibase update for provided project directories.
# The script:
# executes Liquibase update per project and writes logs to liquibase_log.txt.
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

for project_dir in "$@"; do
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
