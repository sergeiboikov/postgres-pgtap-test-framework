---
name: unit-tests-orchestrate
description: Orchestrates the full pgTAP test development cycle (planning, creation, agentic_loop execution, error analysis, and final report).
disable-model-invocation: true
---

# Orchestrate Full pgTAP Unit Test Cycle

## When to Use

Use this skill when you need to run the full cycle for one or more procedures:
planning -> creation -> run -> debug.

## Principles

- Loop state is stored in [`agentic_loop_state.json`](logs/agentic_loop_state.json).
- Process procedures **one at a time**: for each, run CREATE -> DEBUG, then move to the next.
- Do not advance to the next state machine step until the current step's actions are complete.

## State Machine

```text
INIT -> PLAN -> [CREATE -> DEBUG(loop)] -> COMPLETED
```

State machine steps:
- `INIT` — prepare the run
- `PLAN` — obtain and validate the procedure list
- `CREATE` — create tests for the current procedure
- `DEBUG` — iteratively debug failed tests
- `COMPLETED` — all procedures processed

## State Management

Use this script to manage state: [`scripts/agentic_loop.py`](.agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py)

### State Management Commands

| Command | Purpose |
|---------|---------|
| `init --procedures=<list> [--max-iterations=N]` | Initialize a new agentic loop with a procedure list and optional debug iteration limit |
| `show` | Print current state as JSON |
| `advance --step=<STEP>` | Transition to the specified state machine step (INIT, PLAN, CREATE, DEBUG, COMPLETED) |
| `set-plan --plan='<JSON>'` | Save the test plan with scenarios for each procedure |
| `update-scenario --scenario=<name> --status=<status> [--test-file=<path>]` | Update the status of a specific scenario |
| `update-scenarios --scenarios='<JSON>'` | Update scenarios for the current procedure |
| `increment-iteration` | Increment the debug iteration counter |
| `next-procedure` | Move to the next procedure or complete the cycle |
| `get-current-procedure` | Get information about the current procedure and its scenarios |
| `get-current-test-files` | Get test files with status 'created' or 'failed' for the current procedure |
| `get-iteration-history` | Get debug iteration history for the current procedure (JSON) |
| `add-iteration-history --changes="<desc>" --result="<result>"` | Add an entry to iteration history (description of changes and result) |
| `clear-iteration-history` | Clear iteration history (called when moving to the next procedure) |

## Orchestrator Algorithm

### Step 1. INIT

1. If [`agentic_loop_state.json`](logs/agentic_loop_state.json) already exists, read it via `python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" show` and continue from `current_step`.

2. Otherwise launch a subagent with this prompt:
"""
Read and follow the skill: .agents/skills/unit-tests-init/SKILL.md

Output (required at the end of the response):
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

Use `procedure_name` values (folder paths like `schema/function_name`) when calling `init --procedures=`.
"""

3. Wait for the subagent response and initialize state:
```bash
python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" init --procedures="<schema/procedure_name_1>,<schema/procedure_name_2>,..."
```

### Step 2. PLAN

1. Get the procedure list (`procedures` parameter) for planning:
```bash
python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" show
```

2. Launch a subagent with this prompt:
"""
Prepare a list of unit test scenarios for the procedure list.
Read and follow the skill: .agents/skills/unit-tests-plan/SKILL.md

Input:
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

Output (required at the end of the response):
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
"""

3. Save the plan to state:
```bash
python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" set-plan --plan='<JSON array from plan>'
```

4. Transition state to CREATE:
```bash
python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" advance --step=CREATE
```

### Step 3. CREATE (for the current procedure)

1. Get the current procedure and scenario list:
```bash
python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" get-current-procedure
```

This returns JSON:
```json
{
  "procedure_name": "<schema/procedure_name>",
  "scenarios": [
    {
      "name": "<test_name>",
      "description": "<test_description>",
      "test_file": "<schema/procedure_name/test_name>.sql",
      "status": "pending"
    },
    ...
  ]
}
```

2. Launch a subagent with this prompt:
"""
Create pgTAP unit tests for one procedure.

Read and follow the skill: .agents/skills/unit-tests-create/SKILL.md

Input:
```json
{
  "procedure_name": "<schema/procedure_name>",
  "scenarios": [
    {
      "name": "<test_name>",
      "description": "<test_description>",
      "test_file": "<schema/procedure_name/test_name>.sql",
      "status": "pending"
    },
    ...
  ]
}
```

Output (required at the end of the response):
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
"""

3. Save the step result to state:
```bash
python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" update-scenarios --scenarios='<JSON array scenarios from subagent response>'
```

4. Update state:
```bash
python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" advance --step=DEBUG
```

### Step 4. DEBUG (Hybrid Loop)

**How it works:** The DEBUG step delegates control to a subagent with the `unit-tests-debug` skill. The subagent runs the full debug cycle internally, updating state directly. The orchestrator waits for debugging to finish and checks state.

1. Get test files with status `created` and `failed` from state:
```bash
TEST_FILES=$(python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" get-current-test-files)
```

2. Run tests in container mode:
```bash
bash "./start.sh" --mode=container --unit-tests=$TEST_FILES
```

3. Launch a subagent with this prompt:
"""
Return the list of failed unit tests.
Read and follow the skill: .agents/skills/unit-tests-get-failed/SKILL.md

Output (required at the end of the response):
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
"""

4. Save the step result to state:
```bash
python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" update-scenarios --scenarios='<JSON array scenarios from subagent response>'
```

5. If the subagent returned an empty list (all tests passed):
   - Update all scenarios for the current procedure to `pass`:
     ```bash
     python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" update-scenarios --scenarios='[{"test_file":"...","status":"pass"},...]'
     ```
   - Move to the next procedure:
     ```bash
     python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" next-procedure
     ```
   - Check current state:
     ```bash
     python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" show
     ```
     - if `current_step=COMPLETED` -> go to the final report
     - if `current_step=CREATE` -> return to CREATE for the procedure

6. **If there are failures** — launch the debug subagent with **full context**:
"""
Debug failed pgTAP unit tests for the current procedure.
Read and follow the skill: .agents/skills/unit-tests-debug/SKILL.md

Input:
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
  "max_iterations": <max_iterations from state>,
  "current_iteration": <iteration from state>,
  "iteration_history": [
    {
      "iteration": 1,
      "changes_made": "Added NULL check for parameter X",
      "result": "Test fails with error 10306: parameter is required"
    }
  ]
}
```

**Important:** The subagent will run debug iterations internally and update state directly via commands:
- `update-scenarios` — update test statuses
- `increment-iteration` — increment the iteration counter
- `add-iteration-history` — record change history
- `next-procedure` — finish debugging and move to the next procedure

Output (required at the end of the response):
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
"""

7. **Wait for debugging to finish**: The subagent will update state and call `next-procedure` when debugging is complete.

8. Check current state:
  ```bash
  python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" show
  ```
  - if `current_step=COMPLETED` -> go to the final report
  - if `current_step=CREATE` -> return to CREATE for the next procedure

### Step 6. COMPLETED (Final Report)

1. Read final state:
```bash
python ".agents/skills/unit-tests-orchestrate/scripts/agentic_loop.py" show
```
2. Produce a brief report:
   - list of procedures
   - status for each (`pass`, `needs_manual_review`, `fail`)
   - list of created tests
