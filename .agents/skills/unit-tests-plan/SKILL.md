---
name: unit-tests-plan
description: Builds a pgTAP unit test plan from an input list of procedures.
disable-model-invocation: true
---

# Plan Unit Tests

## When to Use

Use this skill when you need to prepare a list of unit tests for a procedure.

## Input

List of procedures to cover with unit tests.

## Steps

1. For each procedure, define test scenarios:
   - `test__when_<condition>_then_<result>`
   - at least one scenario per procedure
2. Analyze existing unit tests for the procedure in `unit_test/source/packages`. Do not include scenarios that are already implemented in the plan.
3. Return the plan as JSON compatible with the `agentic_loop_state.schema.json` schema:
```json
{
  "current_step": "PLAN",
  "procedures": [
    {
      "procedure_name": "<schema/procedure_name_1>",
      "scenarios": [
        {
          "name": "<test_name>",
          "description": "<test_description>",
          "test_file": "<schema/procedure_name_1/test_name>.sql",
          "status": "pending"
        },
        ...
      ]
    },
    ...
  ]
}
```
