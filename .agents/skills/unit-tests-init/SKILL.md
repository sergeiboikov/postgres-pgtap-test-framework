---
name: unit-tests-init
description: Prepares a list of low-coverage procedures for unit test development.
disable-model-invocation: true
---

# Initialize Procedure List for Unit Test Development

## When to Use

Use this skill when you need to:
- Get a list of procedures with the lowest code coverage for subsequent unit test development
- Initialize the full unit test development cycle

## Steps

### Step 1. Initialization
- If the user explicitly specified procedures to cover with unit tests, go to "Return Result".
- If procedures were not explicitly specified, go to the next step.

### Step 2. Run Coverage Calculation
Run the coverage calculation script:

```bash
bash "./start.sh" --mode=container --hard-reset-db --skip-db-update --with-coverage
```
**Note:** The script takes a long time. Wait until it completes successfully: "Test process completed.". If the script exits with an error, stop the process.

### Step 3. Get Low-Coverage Procedures

Run the script to list procedures with the lowest coverage:

```bash
cd <root_folder>/scripts/reports && python get_least_coverage_procedures.py --lines-threshold=50 --line-coverage-threshold=10 --procedures-count=5
```

The report will be saved to [`report_least_coverage_procedures.json`](<root_folder>/piggly/reports/report_least_coverage_procedures.json).

### Step 4. Return Result

Return the result from the JSON report in this format:

```json
{
  "procedures": [
    "<schema/procedure_name_1>",
    "<schema/procedure_name_2>",
    "<schema/procedure_name_3>",
    "<schema/procedure_name_4>",
    "<schema/procedure_name_5>"
  ]
}
```

**Example output:**
```json
{
  "procedures": [
     "i_br_check/check_br",
     "i_br_check/check_acc__sv_bank_acc",
     "i_br_check/check_prior_br_bank_currency",
     "i_br_check/check_prior_br_bank_rouble",
     "i_br_check/exec_check_br"
  ]
}
```

## Notes
- If the schema has fewer than 5 procedures, return all available procedures
