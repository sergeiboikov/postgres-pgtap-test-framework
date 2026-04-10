#!/bin/bash

until pg_isready -h $PG_HOST -p $PG_PORT -d $PG_NAME -U $PG_USER; do
  sleep 1
done

: > /logs/trace.txt
echo "Running all pgTAP unit-tests..." | tee -a /logs/trace.txt
find /source/functions -maxdepth 1 -type d ! -path /source/functions | while read -r dir; do
  find "$dir" -name "*.sql" -type f -exec pg_prove -h "$PG_HOST" -p "$PG_PORT" -d "$PG_NAME" -U "$PG_USER" -v {} +
done 2>&1 | tee -a /logs/trace.txt
echo "Test process without coverage completed."