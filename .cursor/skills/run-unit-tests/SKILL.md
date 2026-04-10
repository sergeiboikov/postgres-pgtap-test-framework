---
name: run-unit-tests
description: Runs and validates unit_test execution flows via start.sh in external and container modes.
---

# Run Unit Test Flows

## When To Apply

- You need to run tests in `external` or `container` mode.
- You need to select the correct command for a task (`--with-coverage`, `--skip-db-update`).

## Basic Execution Sequence

1. Define Git executable path:
   - Run `where.exe git`.
   - Use `bash.exe` from the same Git installation (for example: `C:\Program Files\Git\bin\bash.exe`).
2. Execute commands through Git Bash:
   - `& "C:\Program Files\Git\bin\bash.exe" -lc "cd '/d/GitHub/postgres-pgtap-test-framework' && ./start.sh --mode=container"`
3. Ensure commands are run from the repository root (`/d/GitHub/postgres-pgtap-test-framework` in Git Bash).
4. Choose mode:
   - external DB: `./start.sh --mode=external`
   - local container: `./start.sh --mode=container`
5. Add flags when needed:
   - `--with-coverage`
   - `--skip-db-update`
6. Verify process completion using `exit_code` (`0` means success, non-zero means failure).
7. If process exits non-zero during execution, analyze logs in the `logs` folder.

## Response Format

1. Which command was executed and why.
2. What passed or failed.
3. Next step (rerun, reset, or targeted debugging step).
