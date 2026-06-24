---
name: unit-tests-get-failed
description: This skill helps retrieve the list of failed unit tests from the test execution log.
---

# Get Failed Unit Tests

## When to Use

Use this skill when you need to:
- Get the list of failed unit tests after test execution

## Steps

1. Run the Python script [`get_failed_unit_tests.py`](scripts/logs/get_failed_unit_tests.py) from the repository root:

```bash
python scripts/logs/get_failed_unit_tests.py
```

The script reads `logs/trace.txt` and writes `logs/failed_unit_tests.txt`.

2. Return the list of failed tests for the current procedure in this format:

```json
{
  "procedure_name": "<schema/procedure_name>",
  "scenarios": [
    {
      "test_file": "<schema/procedure_name/test_name>.sql",
      "status": "failed"
    },
    ...
  ]
}
```

If no tests failed, return an empty `scenarios` array.
