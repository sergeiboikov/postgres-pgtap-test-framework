---
name: unit-tests-create
description: This skill helps create pgTAP unit tests for PostgreSQL procedures, following project patterns and conventions.
disable-model-invocation: true
---

# Create Unit Tests

## When to Use

Use this skill when you need to:
- Create new pgTAP unit tests for stored procedures or functions
- Add test scenarios to existing test files

## Steps for Generating Unit Tests

Step 1. Capture the procedure to test and the list of scenarios.
Step 2. Review the unit test framework structure described in `README.md`.
Step 3. Analyze existing unit tests for the procedure under test in `source/functions/`.
Step 4. Follow pgTAP unit test development rules described in `RULES.md`.
Step 5. Gather information about the procedure under test, related tables, and data in those tables using the `db-run-query` skill.
Step 6. Return the list of created files in this format:
```json
{
  "procedure_name": "<schema/procedure_name>",
  "scenarios": [
    {
      "test_file": "<schema/procedure_name/test_name>.sql",
      "status": "created | not_created"
    },
    ...
  ]
}
```
