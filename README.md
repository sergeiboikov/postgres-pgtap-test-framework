# Framework for PostgreSQL Database Unit Testing

[License: MIT](LICENSE)

This project runs PostgreSQL unit tests based on **pgTAP** and generates code coverage using **Piggly**. Tests are executed in Docker, and you can run them in:

- `container` mode (against a local DB container)
- `external` mode (against an existing DB)

The repository ships a **Gilded Rose demo** so you can run tests immediately. The framework itself (`start.sh`, `scripts/`, `lib/`, `source/`, Piggly) is reusable for your own schema and tests.

## Quick Start (Container Mode)

### Prerequisites

- Docker and Docker Compose
- Git Bash on Windows (recommended) or any POSIX shell on Linux/macOS

### Run the demo

1. Copy the environment file and set `LB_PRJ_LIB_PATH` to the absolute path of the `lib/` directory in your clone:
  ```bash
   cp container.env.example container.env
   echo "LB_PRJ_LIB_PATH=$(pwd)/lib" >> container.env
  ```
   The `echo` line works on Linux, macOS, and Git Bash when run from the repository root. On Windows, you can instead edit `container.env` and set `LB_PRJ_LIB_PATH` using the examples in `container.env.example`.
2. Run all tests with Piggly coverage:
  ```bash
   ./start.sh --mode=container --with-coverage
  ```
   Open `piggly/reports/index.html` after a successful run.

![Piggly_coverage](<images/Piggly_coverage.png> "Piggly Coverage Report")

### Demo vs framework


| Demo (Gilded Rose)                                                                          | Framework (reusable)                                                          |
| ------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------- |
| `boikovsa/gildedrose-db:p104.0` database image                                              | `start.sh`, `scripts/`, Docker Compose files                                  |
| `lab.update_quality()` function under test                                                  | `source/functions/` layout and pgTAP runners                                  |
| 3 sample tests in `source/functions/lab/update_quality/`                                    | `RULES.md` test authoring conventions                                         |
| `u_lab` helper schema in `lib/`                                                             | Liquibase project in `lib/` for test helpers                                  |
| `PIGGLY_FILTER_OBJECTS=-s '/lab.update_quality*/'` in `container.env` | Configurable trace spec (see [Piggly coverage scope](#piggly-coverage-scope)) |


### Adapt for your project

1. Point `external.env` or `container.env` at your database credentials.
2. Replace or extend the demo DB image in `docker-compose_container.yml` (container mode).
3. Add helper functions under `lib/functions/` and register them in `lib/changes.xml`.
4. Add tests under `source/functions/<schema>/<function_name>/`.
5. Set the Piggly trace filter to match your functions under test (see [Piggly coverage scope](#piggly-coverage-scope)).

## Architecture
![Logical_diagram](<images/Logical_diagram.svg> "Logical diagram for working the Framework")


### Catalogs Structure

```text
ROOT/
├── docker/
│   ├── Dockerfile                                  # Test runner image (pg_prove, Piggly)
├── lib/                                            # Liquibase project with helper functions for tests
├── logs/                                           # Test execution logs
├── piggly/
│   ├── database.yml                                # Piggly DB config
│   ├── reports/                                    # HTML coverage report
│   └── sonar/coverage.xml                          # Sonar-compatible coverage report
├── scripts/
│   ├── lib/                                        # Shared bash library for test runners
│   │   ├── project_env_common.sh                   # LB_PRJ_* path parsing, validation, and normalization
│   │   └── container_compose.sh                    # Docker Compose helpers for container mode
│   ├── test_process_external.sh                    # External mode runner
│   ├── test_process_container.sh                   # Container mode runner
│   └── run_liquibase.sh                            # Liquibase update helper
├── source/                                         # pgTAP unit tests and run scripts
│   ├── functions/
│   ├── run_all_tests.sh
│   └── run_all_tests_with_coverage.sh
├── AGENTS.md                                       # Instructions for AI agents
├── docker-compose_external.yml                     # Tests against external DB
├── docker-compose_container.yml                    # Tests against local DB
├── container.env(.example)                         # Environment for container mode
├── external.env(.example)                          # Environment for external mode
└── start.sh                                        # Unified launcher
```

### Environment Variables

Copy `container.env.example` or `external.env.example` and fill in the required values. Scripts validate these at startup via `scripts/lib/project_env_common.sh`.

**Container mode** (`container.env`):


| Variable              | Required | Description                                                                         |
| --------------------- | -------- | ----------------------------------------------------------------------------------- |
| `DB_NAME`             | yes      | PostgreSQL database name                                                            |
| `DB_USER`             | yes      | PostgreSQL user                                                                     |
| `DB_PASSWORD`         | yes      | PostgreSQL password                                                                 |
| `LB_PRJ_LIB_PATH`     | yes      | Absolute host path to the `lib/` directory (Liquibase bind mount)                   |
| `LB_PRJ_LIB_TARGET`   | yes      | Container mount target for `lib/` (default: `/liquibase/projects/lib`)              |
| `UPDATE_PROJECT_VARS` | yes      | Comma-separated list of `LB_PRJ_*_PATH` variables to apply (e.g. `LB_PRJ_LIB_PATH`) |
| `PIGGLY_FILTER_OBJECTS` | no     | Piggly `-s`/`-r` filters for coverage mode (empty: all procedures) |


**External mode** (`external.env`):


| Variable              | Required | Description                                                                         |
| --------------------- | -------- | ----------------------------------------------------------------------------------- |
| `DB_HOST`             | yes      | PostgreSQL host                                                                     |
| `DB_PORT`             | yes      | PostgreSQL port                                                                     |
| `DB_NAME`             | yes      | PostgreSQL database name                                                            |
| `DB_USER`             | yes      | PostgreSQL user                                                                     |
| `DB_PASSWORD`         | yes      | PostgreSQL password                                                                 |
| `LB_PRJ_LIB_PATH`     | yes      | Absolute host path to the `lib/` directory (Liquibase bind mount)                   |
| `LB_PRJ_LIB_TARGET`   | yes      | Container mount target for `lib/` (default: `/liquibase/projects/lib`)              |
| `UPDATE_PROJECT_VARS` | yes      | Comma-separated list of `LB_PRJ_*_PATH` variables to apply (e.g. `LB_PRJ_LIB_PATH`) |
| `PIGGLY_FILTER_OBJECTS` | no     | Piggly `-s`/`-r` filters for coverage mode (empty: all procedures) |


See [Cross-platform paths](#cross-platform-paths) for platform-specific `LB_PRJ_LIB_PATH` examples.

## Requirements

- Docker and Docker Compose
- For `container` mode: `container.env` (copy from `container.env.example`; see [Environment Variables](#environment-variables))
- For `external` mode: `external.env` with DB connection details (see [Environment Variables](#environment-variables))

## Cross-platform paths

Liquibase bind-mounts the `lib/` folder into the update container. Set `LB_PRJ_LIB_PATH` to the **absolute host path** of the `lib/` directory. The shared library in `scripts/lib/` normalizes Git Bash and Windows paths before Docker Compose runs.


| Platform                         | Example `LB_PRJ_LIB_PATH`                                     |
| -------------------------------- | ------------------------------------------------------------- |
| Linux/macOS (from repo root)     | `$(pwd)/lib` or `/home/you/postgres-pgtap-test-framework/lib` |
| Windows (Git Bash)               | `d/GitHub/postgres-pgtap-test-framework/lib`                  |
| Windows (path with drive letter) | `D:/GitHub/postgres-pgtap-test-framework/lib`                 |


## Docker Images


| Image                           | Purpose                                   | Source     |
| ------------------------------- | ----------------------------------------- | ---------- |
| `boikovsa/nsd-unit-test:1.0.7`  | Test runner (pg_prove, Piggly)            | Docker Hub |
| `boikovsa/gildedrose-db:p104.0` | Demo PostgreSQL database (container mode) | Docker Hub |
| `liquibase/liquibase:4.30`      | Applies `lib/` changesets                 | Docker Hub |


Pull the test runner image (Docker Compose pulls it automatically when missing):

```bash
docker pull boikovsa/nsd-unit-test:1.0.7
```

## Unified Launcher (Recommended)

Use `start.sh` as the single entrypoint:

```bash
./start.sh --mode=container|external [--with-coverage] [--unit-tests=PATH,...]
```

Options:

- `--mode=container|external` (required) — run tests against a database in container or an external database
- `--with-coverage` — run tests with coverage output in Piggly; not used together with `--unit-tests`
- `--unit-tests=LIST` — comma-separated paths relative to `source/functions/`; if omitted, all `*.sql` files are executed; not used together with `--with-coverage`
- `--help`, `-h` — show help message

Run all the demo tests:

```bash
./start.sh --mode=container 
```

Run one demo test:

```bash
./start.sh --mode=container \
  --unit-tests=lab/update_quality/test__when_update_quality_for_aged_brie_then_quality_increases.sql
```

Run multiple tests (comma-separated, no spaces):

```bash
./start.sh --mode=container \
  --unit-tests=lab/update_quality/test__when_update_quality_for_aged_brie_then_quality_increases.sql,lab/update_quality/test__when_update_quality_for_any_item_then_quality_never_negative.sql
```

## Container Database Mode

Uses `docker-compose_container.yml`:

- starts `unit-test-db`
- runs Liquibase update container via `unit-test-liquibase` against database in the `unit-test-db`
- runs tests in `unit-test-source`

## External Database Mode

Uses `docker-compose_external.yml`:

- runs Liquibase update via `unit-test-liquibase` against external database
- runs tests in `unit-test-source`

Configure `external.env` (see [Environment Variables](#environment-variables)).

## Connecting from DBeaver

When `unit-test-db` is running, PostgreSQL is exposed on host port `5435`:

- Host: `localhost` (or `127.0.0.1`)
- Port: `5435`
- Database: `DB_NAME` from `container.env`
- Username: `DB_USER` from `container.env`
- Password: `DB_PASSWORD` from `container.env`

## How Tests Run

`source/run_all_tests.sh` and `source/run_all_tests_with_coverage.sh`:

1. wait until PostgreSQL is ready
2. run pgTAP tests using `pg_prove`
3. generate Piggly report and `piggly/sonar/coverage.xml` (coverage mode only)

### Piggly coverage scope

Coverage mode uses Piggly `trace`, `untrace`, and `report` with `-s` (select) or `-r` (reject) filters that control which procedures to instrument. Set `PIGGLY_FILTER_OBJECTS` in `container.env` or `external.env`:

```bash
PIGGLY_FILTER_OBJECTS="-s '/^e_schema1\./' \
  -s '/^e_schema2\./' \
  -s i_schema.procedure1 \
  -s i_schema.procedure2"
```

The demo default instruments only the Gilded Rose function: `-s '/lab.update_quality*/'`. Leave `PIGGLY_FILTER_OBJECTS` as is to use that default, set it to an empty value to instrument all database procedures, or define your own filters as above.

## SonarQube Integration

`sonar-project.properties` points SonarQube to source paths and `piggly/sonar/coverage.xml`.

Run scanner:

```bash
docker run \
    --rm \
    -e SONAR_HOST_URL="http://host.docker.internal:9000" \
    -e SONAR_TOKEN="<your-sonar-token>" \
    -v "<absolute path to ROOT project folder>:/usr/src" \
    sonarsource/sonar-scanner-cli
```

## Troubleshooting

- **DB container not healthy:** check `docker logs unit-test-db`; ensure port `5435` is free.
- **Liquibase bind mount failed:** verify `LB_PRJ_LIB_PATH` points to the `lib/` directory on the host.
- **No tests found:** confirm SQL files live under `source/functions/<schema>/<function>/`.
