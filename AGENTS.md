# AGENTS.md

## Purpose

Agent-specific working rules for this repository.
This file intentionally avoids operational duplication and points to canonical project docs.

## Canonical References

- Runtime setup, folder map, run commands, and Sonar usage: `README.md`
- pgTAP and helper-function conventions for test authoring: `RULES.md`

If guidance conflicts, follow this precedence:
1. User request
2. `AGENTS.md`
3. `RULES.md`
4. `README.md`

## Agent Working Rules

1. Keep changes minimal and scoped to the requested task.
2. Prefer updating existing SQL/tests/scripts over adding new tooling.
3. When touching execution logic, keep `start.sh`, related files in `scripts/`, and `docker-compose*.yml` consistent.
4. Do not edit generated artifacts unless explicitly requested:
   - `piggly/reports/`
   - `piggly/sonar/coverage.xml`
   - files under `logs/`
5. For test authoring, follow naming, file layout, and structure rules from `RULES.md`.

## Validation Policy

Choose the nearest relevant validation flow described in `README.md`:
- external mode for connection and running unit-tests on external database.
- container mode for connection and running unit-tests on database in docker container.

If full validation cannot be executed, explicitly report:
- what was not run
- why it was skipped
- what remains to verify
