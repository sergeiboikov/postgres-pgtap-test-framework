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

## Steps

1. Run the query with:

```bash
bash -c "DOCKER_HOST=tcp://127.0.0.1:34543 docker exec -t unit-test-db psql -U cont_admin -d alamdbcont -c \"<SQL_QUERY>\""
```

Where:
- `<SQL_QUERY>` — the SQL query to execute

**Examples:**

```bash
# Simple SELECT
bash -c "DOCKER_HOST=tcp://127.0.0.1:34543 docker exec -t unit-test-db psql -U cont_admin -d alamdbcont -c \"SELECT COUNT(*) FROM public.t_table where mnemo = 'CASH';\""

# Get table structure
bash -c "DOCKER_HOST=tcp://127.0.0.1:34543 docker exec -t unit-test-db psql -U cont_admin -d alamdbcont -c \"\d public.t_table\""
```

## Constraints

- Run only `SELECT` queries with `LIMIT 10` on the database;
- Do not run any operations that modify or delete data.
