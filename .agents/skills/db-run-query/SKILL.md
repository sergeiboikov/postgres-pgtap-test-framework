---
name: db-run-query
description: This skill helps run SQL queries against the "unit-test-db" database and read results via a Docker container.
---

# Run SQL Queries Against the "unit-test-db" Database

## When to Use

Use this skill when you need to:
- Run an arbitrary SQL query against the database in the "unit-test-db" container
- Fetch data from tables for analysis or debugging
- Check database state after running tests
- Inspect table structure or contents

## Prerequisites

- `unit-test-db` must be running (for example via `./start.sh --mode=container`)
- Credentials come from `container.env` (defaults in `container.env.example`: user `gilded`, database `gilded_rose`)

## Steps

1. Run the query with:

```bash
docker exec -t unit-test-db psql -U gilded -d gilded_rose -c "<SQL_QUERY>"
```

Where:
- `<SQL_QUERY>` — the SQL query to execute
- Replace `gilded` / `gilded_rose` with `DB_USER` / `DB_NAME` from your `container.env` when they differ

**Examples:**

```bash
# Simple SELECT
docker exec -t unit-test-db psql -U gilded -d gilded_rose -c "SELECT COUNT(*) FROM lab.item LIMIT 10;"

# Get table structure
docker exec -t unit-test-db psql -U gilded -d gilded_rose -c "\d lab.item"
```

## Constraints

- Run only `SELECT` queries with `LIMIT 10` on the database;
- Do not run any operations that modify or delete data.
