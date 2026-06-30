#!/bin/bash

SOURCE_ROOT="${SOURCE_ROOT:-/source}"
LOG_ROOT="${LOG_ROOT:-/logs}"
PIGGLY_ROOT="${PIGGLY_ROOT:-/piggly}"

run_piggly() {
  if [ -n "${PIGGLY_FILTER_OBJECTS:-}" ]; then
    # shellcheck disable=SC2086
    eval "piggly $* ${PIGGLY_FILTER_OBJECTS}"
  else
    piggly "$@"
  fi
}

until pg_isready -h $PG_HOST -p $PG_PORT -d $PG_NAME -U $PG_USER; do
  sleep 1
done

run_piggly trace

echo "Running all pgTAP unit-tests..."
trace_file="${LOG_ROOT}/trace.txt"
> "$trace_file"

failed=0
while IFS= read -r dir; do
  if ! find "$dir" -name "*.sql" -type f -exec pg_prove -h "$PG_HOST" -p "$PG_PORT" -d "$PG_NAME" -U "$PG_USER" -f {} + >> "$trace_file" 2>&1; then
    failed=1
  fi
done < <(find "${SOURCE_ROOT}/functions" -maxdepth 1 -type d ! -path "${SOURCE_ROOT}/functions")

run_piggly untrace

run_piggly report -f "$trace_file" -c "${PIGGLY_ROOT}/cache/" -x "${PIGGLY_ROOT}/sonar/coverage.xml" -o "${PIGGLY_ROOT}/reports"

echo "Test process with coverage completed. See report in /piggly/reports/index.html"

exit $failed
