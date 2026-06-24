#!/bin/bash

SOURCE_ROOT="${SOURCE_ROOT:-/source}"
LOG_ROOT="${LOG_ROOT:-/logs}"

# Parse arguments
UNIT_TESTS=""

for arg in "$@"; do
  case "$arg" in
    --unit-tests=*)
      UNIT_TESTS="${arg#--unit-tests=}"
      ;;
  esac
done

until pg_isready -h $PG_HOST -p $PG_PORT -d $PG_NAME -U $PG_USER; do
  sleep 1
done

# Запуск pgtap тестов
echo "Running all pgTAP unit-tests..."
trace_file="${LOG_ROOT}/trace.txt"
> "$trace_file"

failed=0

if [ -n "$UNIT_TESTS" ]; then
  # Run specific unit tests from the comma-separated list
  # Save and restore IFS to avoid side effects
  OLD_IFS="$IFS"
  IFS=','
  set -- $UNIT_TESTS
  IFS="$OLD_IFS"
  for test do
    test_path="${SOURCE_ROOT}/functions/$test"
    if [ -f "$test_path" ]; then
      if [ -n "$PG_SESSION_ROLE" ]; then
        if ! env PGOPTIONS="-c role=$PG_SESSION_ROLE" pg_prove -h "$PG_HOST" -p "$PG_PORT" -d "$PG_NAME" -U "$PG_USER" -f "$test_path" >> "$trace_file" 2>&1; then
          failed=1
        fi
      else
        if ! pg_prove -h "$PG_HOST" -p "$PG_PORT" -d "$PG_NAME" -U "$PG_USER" -f "$test_path" >> "$trace_file" 2>&1; then
          failed=1
        fi
      fi
    else
      echo "Warning: Test file not found: $test_path" >> "$trace_file"
      failed=1
    fi
  done
else
  # Run all *.sql files
  while IFS= read -r dir; do
    if [ -n "$PG_SESSION_ROLE" ]; then
      if ! find "$dir" -name "*.sql" -type f -exec env PGOPTIONS="-c role=$PG_SESSION_ROLE" pg_prove -h "$PG_HOST" -p "$PG_PORT" -d "$PG_NAME" -U "$PG_USER" -f {} + >> "$trace_file" 2>&1; then
        failed=1
      fi
    else
      if ! find "$dir" -name "*.sql" -type f -exec pg_prove -h "$PG_HOST" -p "$PG_PORT" -d "$PG_NAME" -U "$PG_USER" -f {} + >> "$trace_file" 2>&1; then
        failed=1
      fi
    fi
  done < <(find "${SOURCE_ROOT}/functions" -maxdepth 1 -type d ! -path "${SOURCE_ROOT}/functions")
fi

echo "Running all pgTAP unit-tests completed. See ${trace_file} for details."
exit $failed
