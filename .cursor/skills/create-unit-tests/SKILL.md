---
name: create-unit-tests
description: Designs and writes pgTAP unit tests for PostgreSQL functions, procedures. Use when the user asks to create, extend, fix, or speed up pgtap tests.
---

# pgTAP Unit Tests

## Mandatory Rules Source

Before creating or modifying tests, always apply rules from `RULES.md`.
If this skill conflicts with `RULES.md`, `RULES.md` takes priority.

## When To Apply

Apply this skill when the request is related to:
- `pgtap`, `pgTAP`
- SQL/PLpgSQL unit tests
- testing functions, procedures

## Quick Workflow

1. Read `RULES.md` and capture test constraints.
2. Identify the test target and create a folder named after the function/procedure.
3. Define a scenario using `when_<condition>_then_<result>` and a separate `test__...sql` file.
8. Run tests with `start.sh` with appropriate arguments.

## Quality Checks Before Delivery

- All asserts are meaningful and non-duplicated.
- No dependency on local time, timezone, or random row ordering.
- Test plan matches the actual number of asserts.
- Setup and teardown do not leak state between tests.

## Structure Recommendations

- Use a dedicated folder per tested function/procedure.
- Use a dedicated file per scenario.

## Response Format

1. Briefly explain which guarantee each block verifies.
4. Suggest additional edge cases for future expansion.
