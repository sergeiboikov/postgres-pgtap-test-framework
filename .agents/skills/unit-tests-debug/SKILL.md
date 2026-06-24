---
name: unit-tests-debug
description: This skill helps debug failed pgTAP unit tests for PostgreSQL procedures using an iterative approach with test runs, log analysis, and error fixes. Updates state directly via agentic_loop.py commands.
disable-model-invocation: true
---

# Debug Unit Tests (Hybrid Loop)

## When to Use

Use this skill when you need to:
- Fix failed pgTAP unit tests
- Analyze test execution errors
- Iteratively run tests until they pass

**Important:** This skill runs in **hybrid loop** mode — it performs all debug iterations within a single subagent invocation and updates state directly via `agentic_loop.py` commands.

## Input

Receive the following data from the orchestrator:
```json
{
  "procedure_name": "<schema/procedure_name>",
  "scenarios": [
    {
      "test_file": "<schema/procedure_name/test_name>.sql",
      "status": "failed"
    },
    ...
  ],
  "max_iterations": <max_iterations>,
  "current_iteration": <current_iteration>,
  "iteration_history": [
    {
      "iteration": 1,
      "changes_made": "Added NULL check for parameter X",
      "result": "Test fails with error 10306: parameter is required"
    }
  ]
}
```

**Note:** `iteration_history` contains the history of previous debug attempts. Use this information to avoid repeating the same fixes.

## Steps for Debugging Unit Tests

### Step 1. Get the List of Tests to Debug

Capture the procedure and the list of unit tests that are failing.

### Step 2. Run Tests

Run tests by passing the list as the `--unit-tests` argument:

```bash
bash "./start.sh" --mode=container --skip-db-update --unit-tests=<test_list>
```

Where:
- `<test_list>` — list of tests from Step 1 in this format:
```
<schema/procedure_name/test_name1>.sql,<schema/procedure_name/test_name2>.sql
```

### Step 3. Analyze the Test Execution Log

After running the command, analyze the test execution log:
[`logs/trace.txt`](logs/trace.txt)

Look for in the log:
- Error messages (FAILED, not ok, error)
- PostgreSQL error codes (e.g., 3561, 10306)
- Stack trace and NOTICE messages
- Individual test results (ok/FAILED)

### Step 4. Gather Additional Context (Start of Loop)

When needed, use available tools to gather additional context:

#### 4.1. Skills
- [`db-run-query`](.agents/skills/db-run-query/SKILL.md) — run SQL queries and gather additional context (table structure, constraints, sample data) from the database.

#### 4.2. Read Files
- Review the source code of the procedure under test
- Review source code of objects related to the procedure
- Review existing helper functions in [`lib/packages/`](lib/packages/)

#### 4.3. Previous Iteration History
- Check `iteration_history` in the input data
- **Do not repeat fixes that were already applied**
- If you see a recurring error, try a different approach

### Step 5. Fix the Error

Based on log analysis and gathered context:
1. Determine the root cause of the error
2. Apply the necessary fixes to the test code or the procedure under test
3. Explain the cause of the error and the proposed fix to the user
4. Do not fix formatting or code style — focus only on fixing the error

### Step 6. Re-run Tests

Run tests by passing the list as the `--unit-tests` argument:

```bash
bash "./start.sh" --mode=container --skip-db-update --unit-tests=<test_list>
```
Where:
- `<test_list>` — list of tests in this format:
```
<schema/procedure_name/test_name1>.sql,<schema/procedure_name/test_name2>.sql
```

### Step 7. Re-analyze the Test Execution Log

1. Analyze the test execution log: [`logs/trace.txt`](logs/trace.txt)

2. Update scenario statuses in state directly:
  ```bash
  python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" update-scenarios --scenarios='[{"test_file":"...","status":"pass"},...]'
  ```

3. If tests passed (all status=pass):
   - Clear iteration history:
     ```bash
     python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" clear-iteration-history
     ```
   - Go to **Step 8** (completion)

4. If there are scenarios with status `failed`:
   - Check the iteration counter:
     ```bash
     python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" show
     ```
   - If `iteration >= max_iterations`:
     - Update scenario status to `needs_manual_review`:
       ```bash
       python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" update-scenarios --scenarios='[{"test_file":"...","status":"needs_manual_review"},...]'
       ```
     - Go to **Step 8** (completion)
   - If `iteration < max_iterations`:
     - **Record in iteration history:**
       ```bash
       python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" add-iteration-history --changes="<description of changes>" --result="<result>"
       ```
     - Increment the iteration counter:
       ```bash
       python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" increment-iteration
       ```
     - **Return to Step 2** (re-run tests)

### Step 8. Complete Debugging

**Important:** After all iterations finish (success or max_iterations reached):

1. **Advance to the next procedure:**
   ```bash
   python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" next-procedure
   ```

2. **Return the final result in this format:**
   ```json
   {
     "procedure_name": "<schema/procedure_name>",
     "scenarios": [
       {
         "test_file": "<schema/procedure_name/test_name>.sql",
         "status": "pass | needs_manual_review"
       },
       ...
     ]
   }
   ```

**Note:** The orchestrator will check state after the subagent completes and continue automatically.
