---
name: unit-tests-run
description: This skill helps run pgTAP unit tests.
disable-model-invocation: true
---

# Run Unit Tests

## When to Use

Use this skill when you need to:
- Run all unit tests or individual test files
- Run tests with code coverage analysis (Piggly)
- Work with a database in a container

## Rules

- When running pgTAP unit tests, follow the instructions in the [`Running unit tests`](README.md) section
- Launch script: [`start.sh`](start.sh)
- Before running the script, always run this command from the repository root:
```bash
bash "./start.sh" --help
``` 

- Standard run artifacts:
  - `logs/trace.txt`
  - `logs/failed_unit_tests.txt` (after running `scripts/logs/get_failed_unit_tests.py`)
