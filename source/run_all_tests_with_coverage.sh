#!/bin/bash

until pg_isready -h $PG_HOST -p $PG_PORT -d $PG_NAME -U $PG_USER; do
  sleep 1
done

piggly trace \
  -s '/lab.update_quality*/'

: > /logs/trace.txt
echo "Running all pgTAP unit-tests..." | tee -a /logs/trace.txt
find /source/functions -maxdepth 1 -type d ! -path /source/functions | while read -r dir; do
  find "$dir" -name "*.sql" -type f -exec pg_prove -h "$PG_HOST" -p "$PG_PORT" -d "$PG_NAME" -U "$PG_USER" -v {} +
done 2>&1 | tee -a /logs/trace.txt

piggly untrace \
  -s '/lab.update_quality*/'

piggly report -f /logs/trace.txt -c /piggly/cache/ -x /piggly/sonar/coverage.xml -o /piggly/reports \
  -s '/lab.update_quality*/' \
  2> /logs/report.txt

echo "Test process with coverage completed. See report in /piggly/reports/index.html"
