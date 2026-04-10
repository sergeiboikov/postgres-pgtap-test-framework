# Framework for PostgreSQL Database Unit Testing

This project runs PostgreSQL unit tests based on **pgTAP** and generates code coverage using **Piggly**.
Tests are executed in Docker, and you can run them in:

- `external` mode (against an existing DB)
- `container` mode (against a local DB container)

## Architecture

### Catalogs Structure

```text
ROOT/
├── lib/                                            # Liquibase project with helper functions for tests
├── logs/                                           # Test execution logs
├── piggly/
│   ├── database.yml                                # Piggly DB config
│   ├── reports/                                    # HTML coverage report
│   └── sonar/coverage.xml                          # Sonar-compatible coverage report
├── scripts/
│   ├── test_process_external.sh                    # External mode runner
│   ├── test_process_container.sh                   # Container mode runner
│   └── run_liquibase.sh                            # Liquibase update helper
├── source/                                         # pgTAP unit tests and run scripts
│   ├── functions/
│   ├── run_all_tests.sh
│   └── run_all_tests_with_coverage.sh
├── docker-compose_external.yml                     # Tests against external DB
├── docker-compose_container.yml                    # Tests against local DB
├── container.env(.example)                         # Environment for container mode
├── external.env(.example)                          # Environment for external mode
├── AGENTS.md                                       # Instructions for AI agents
└── start.sh                                        # Unified launcher
```

## Requirements

- Docker and Docker Compose
- For `external` mode: configured `external.env`
- For `container` mode: configured `container.env`

## Unified Launcher (Recommended)

Use `start.sh` as the single entrypoint:

```bash
./start.sh --mode=container|external [--skip-db-update] [--with-coverage]
```

Options:

- `--mode=external|container` (required) - run tests against external database or database in container
- `--with-coverage` - run tests with coverage output in Piggly
- `--skip-db-update` - skip Liquibase update database before testing
- `--help`

## Container Database Mode

Uses `docker-compose_container.yml`:

- starts `unit-test-db`
- runs Liquibase update container via `unit-test-liquibase` against database in the `unit-test-db`
- runs tests in `unit-test-source`

## External Database Mode

Uses `docker-compose_external.yml`:
- runs Liquibase update via `unit-test-liquibase` against external database
- runs tests in `unit-test-source`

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
3. generate Piggly report and `piggly/sonar/coverage.xml`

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
