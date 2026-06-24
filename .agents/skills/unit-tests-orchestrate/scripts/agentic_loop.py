#!/usr/bin/env python3
"""State management for pgTAP unit test agentic loop."""

from __future__ import annotations

import argparse
import json
import sys
from enum import Enum
from pathlib import Path
from typing import Any


class StateStep(str, Enum):
    INIT = "INIT"
    PLAN = "PLAN"
    CREATE = "CREATE"
    DEBUG = "DEBUG"
    COMPLETED = "COMPLETED"


DEFAULT_MAX_ITERATIONS = 5
STATE_FILE_NAME = "agentic_loop_state.json"


def unit_test_root() -> Path:
    return Path(__file__).resolve().parents[4]


def state_file_path() -> Path:
    return unit_test_root() / "logs" / STATE_FILE_NAME


def _empty_state() -> dict[str, Any]:
    return {
        "current_step": StateStep.INIT.value,
        "procedures": [],
        "current_procedure_index": 0,
        "iteration": 0,
        "max_iterations": DEFAULT_MAX_ITERATIONS,
        "iteration_history": [],
    }


def init_state(procedures: list[str], max_iterations: int = DEFAULT_MAX_ITERATIONS) -> dict[str, Any]:
    normalized = [item.strip() for item in procedures if item.strip()]
    if not normalized:
        raise ValueError("At least one procedure is required")

    state = _empty_state()
    # Initialize procedures with empty scenarios arrays
    state["procedures"] = [
        {"procedure_name": proc, "scenarios": []}
        for proc in normalized
    ]
    state["max_iterations"] = max_iterations
    state["current_step"] = StateStep.PLAN.value
    save_state(state)
    return state


def load_state() -> dict[str, Any]:
    path = state_file_path()
    if not path.is_file():
        raise FileNotFoundError(f"State file not found: {path}")

    with open(path, encoding="utf-8") as file:
        state = json.load(file)

    return state


def save_state(state: dict[str, Any]) -> None:
    path = state_file_path()
    path.parent.mkdir(parents=True, exist_ok=True)

    with open(path, "w", encoding="utf-8") as file:
        json.dump(state, file, ensure_ascii=False, indent=2)
        file.write("\n")


def advance_step(state: dict[str, Any], new_step: StateStep) -> dict[str, Any]:
    state["current_step"] = new_step.value
    save_state(state)
    return state


def current_procedure(state: dict[str, Any]) -> str | None:
    index = state["current_procedure_index"]
    procedures = state["procedures"]
    if index >= len(procedures):
        return None
    return procedures[index]["procedure_name"]


def current_procedure_entry(state: dict[str, Any]) -> dict[str, Any] | None:
    """Get the full procedure entry (with procedure_name and scenarios) for the current index."""
    index = state["current_procedure_index"]
    procedures = state["procedures"]
    if index >= len(procedures):
        return None
    return procedures[index]


def set_scenarios_for_procedure(
    state: dict[str, Any],
    procedure_name: str,
    scenarios: list[dict[str, Any]],
) -> dict[str, Any]:
    """Set scenarios for a specific procedure."""
    for proc_entry in state["procedures"]:
        if proc_entry["procedure_name"] == procedure_name:
            proc_entry["scenarios"] = scenarios
            break
    save_state(state)
    return state


def set_plan(state: dict[str, Any], plan: list[dict[str, Any]]) -> dict[str, Any]:
    """Store the test plan with scenarios for each procedure.
    
    The plan should be a list of objects with 'procedure_name' and 'scenarios' fields.
    This updates the procedures array in the state.
    """
    # Validate and normalize the plan
    normalized_procedures = []
    for item in plan:
        proc_name = item.get("procedure_name")
        if proc_name:
            scenarios = item.get("scenarios", [])
            # Ensure each scenario has required fields
            normalized_scenarios = []
            for scenario in scenarios:
                normalized_scenarios.append({
                    "name": scenario.get("name", ""),
                    "description": scenario.get("description", ""),
                    "test_file": scenario.get("test_file", ""),
                    "status": scenario.get("status", "pending"),
                })
            normalized_procedures.append({
                "procedure_name": proc_name,
                "scenarios": normalized_scenarios,
            })
    
    state["procedures"] = normalized_procedures
    save_state(state)
    return state


def get_scenarios_for_procedure(state: dict[str, Any], procedure: str) -> list[dict[str, Any]] | None:
    """Get the list of scenarios for a specific procedure."""
    for item in state.get("procedures", []):
        if item.get("procedure_name") == procedure:
            return item.get("scenarios", [])
    return None


def get_current_scenarios(state: dict[str, Any]) -> list[dict[str, Any]]:
    """Get scenarios for the current procedure."""
    proc_entry = current_procedure_entry(state)
    if proc_entry:
        return proc_entry.get("scenarios", [])
    return []


def update_scenario_status(
    state: dict[str, Any],
    scenario_name: str,
    status: str,
    test_file: str | None = None,
) -> dict[str, Any]:
    """Update the status of a specific scenario."""
    proc_entry = current_procedure_entry(state)
    if not proc_entry:
        raise ValueError("No current procedure to update scenario for")
    
    for scenario in proc_entry["scenarios"]:
        if scenario["name"] == scenario_name:
            scenario["status"] = status
            if test_file:
                scenario["test_file"] = test_file
            break
    
    save_state(state)
    return state


def update_scenarios_for_current_procedure(
    state: dict[str, Any],
    scenarios: list[dict[str, Any]],
) -> dict[str, Any]:
    """Update scenarios for the current procedure by matching on test_file.
    
    The input scenarios should have test_file and status fields.
    This function updates the status of matching scenarios while preserving
    other fields (name, description).
    """
    proc_entry = current_procedure_entry(state)
    if not proc_entry:
        raise ValueError("No current procedure to update scenarios for")
    
    # Create a mapping of test_file to status from the input
    status_map = {}
    for scenario in scenarios:
        test_file = scenario.get("test_file")
        status = scenario.get("status")
        if test_file and status:
            status_map[test_file] = status
    
    # Update existing scenarios that match by test_file
    for existing_scenario in proc_entry["scenarios"]:
        test_file = existing_scenario.get("test_file")
        if test_file in status_map:
            existing_scenario["status"] = status_map[test_file]
    
    save_state(state)
    return state


def increment_iteration(state: dict[str, Any]) -> dict[str, Any]:
    state["iteration"] += 1
    save_state(state)
    return state


def add_iteration_history(
    state: dict[str, Any],
    changes_made: str,
    result: str,
) -> dict[str, Any]:
    """Add an entry to the iteration history for the current procedure."""
    import datetime
    
    current_proc = current_procedure(state)
    history_entry = {
        "iteration": state["iteration"],
        "procedure_name": current_proc or "",
        "changes_made": changes_made,
        "result": result,
        "timestamp": datetime.datetime.now().isoformat(),
    }
    state["iteration_history"].append(history_entry)
    save_state(state)
    return state


def get_iteration_history(state: dict[str, Any]) -> list[dict[str, Any]]:
    """Get iteration history for the current procedure."""
    current_proc = current_procedure(state)
    return [
        entry for entry in state.get("iteration_history", [])
        if entry.get("procedure_name") == current_proc
    ]


def clear_iteration_history(state: dict[str, Any]) -> dict[str, Any]:
    """Clear iteration history (called when moving to next procedure)."""
    state["iteration_history"] = []
    save_state(state)
    return state


def record_result(
    state: dict[str, Any],
    scenario_name: str,
    status: str,
    test_file: str | None = None,
) -> dict[str, Any]:
    """Record result for a specific scenario in the current procedure."""
    return update_scenario_status(state, scenario_name, status, test_file)


def next_procedure(state: dict[str, Any]) -> dict[str, Any]:
    state["current_procedure_index"] += 1
    state["iteration"] = 0
    state["iteration_history"] = []

    if state["current_procedure_index"] >= len(state["procedures"]):
        state["current_step"] = StateStep.COMPLETED.value
    else:
        state["current_step"] = StateStep.CREATE.value

    save_state(state)
    return state


def _parse_csv_list(value: str) -> list[str]:
    return [item.strip() for item in value.split(",") if item.strip()]


def _print_state(state: dict[str, Any]) -> None:
    print(json.dumps(state, ensure_ascii=False, indent=2))


def get_current_procedure_info(state: dict[str, Any]) -> dict[str, Any] | None:
    """Extract current procedure and its scenarios from state.
    
    Returns a dict with:
    - procedure: the current procedure name from procedures[current_procedure_index]
    - scenarios: the scenarios array from the plan object matching the current procedure
    """
    index = state.get("current_procedure_index", 0)
    procedures = state.get("procedures", [])
    
    if index >= len(procedures):
        return None
    
    current_procedure_entry = procedures[index]
    procedure_name = current_procedure_entry.get("procedure_name")
    scenarios = current_procedure_entry.get("scenarios", [])
    
    return {
        "procedure_name": procedure_name,
        "scenarios": scenarios,
    }


def get_current_test_files(state: dict[str, Any]) -> list[str]:
    """Get list of test files with ['created', 'failed'] statuses for current procedure.
    
    Returns a list of test_file paths for scenarios with statuses=['created', 'failed'].
    """
    proc_entry = current_procedure_entry(state)
    if not proc_entry:
        return []
    
    test_files = []
    for scenario in proc_entry.get("scenarios", []):
        if scenario.get("status") in ["created", "failed"]:
            test_file = scenario.get("test_file")
            if test_file:
                test_files.append(test_file)
    
    return test_files


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Manage agentic loop state for pgTAP unit tests")
    subparsers = parser.add_subparsers(dest="command", required=True)

    subparsers.add_parser(
        "get-iteration-history",
        help="Get iteration history for current procedure as JSON",
    )

    add_history_parser = subparsers.add_parser(
        "add-iteration-history",
        help="Add an entry to iteration history",
    )
    add_history_parser.add_argument(
        "--changes",
        required=True,
        help="Description of changes made in this iteration",
    )
    add_history_parser.add_argument(
        "--result",
        required=True,
        help="Result of this iteration (e.g., 'still failing', 'passed')",
    )

    subparsers.add_parser(
        "clear-iteration-history",
        help="Clear iteration history (called when moving to next procedure)",
    )

    init_parser = subparsers.add_parser("init", help="Initialize a new agentic loop run")
    init_parser.add_argument(
        "--procedures",
        required=True,
        help="Comma-separated list of procedures, e.g. i_clr/check_work_end_time",
    )
    init_parser.add_argument(
        "--max-iterations",
        type=int,
        default=DEFAULT_MAX_ITERATIONS,
        help=f"Maximum debug iterations per procedure (default: {DEFAULT_MAX_ITERATIONS})",
    )

    subparsers.add_parser("show", help="Print current state as JSON")

    advance_parser = subparsers.add_parser("advance", help="Transition to a new step")
    advance_parser.add_argument(
        "--step",
        required=True,
        choices=[step.value for step in StateStep],
        help="Target state machine step",
    )

    set_plan_parser = subparsers.add_parser(
        "set-plan",
        help="Store the test plan with scenarios for each procedure",
    )
    set_plan_parser.add_argument(
        "--plan",
        required=True,
        help="JSON string representing the plan array, e.g. '[{\"procedure_name\":\"i_clr/test\",\"scenarios\":[{\"name\":\"test__when_a_then_b\",\"description\":\"...\",\"test_file\":\"...\",\"status\":\"pending\"}]}]'",
    )

    update_scenario_parser = subparsers.add_parser(
        "update-scenario",
        help="Update status of a specific scenario",
    )
    update_scenario_parser.add_argument(
        "--scenario",
        required=True,
        help="Name of the scenario to update",
    )
    update_scenario_parser.add_argument(
        "--status",
        required=True,
        choices=["pending", "created", "not_created", "pass", "fail", "needs_manual_review"],
        help="New status for the scenario",
    )
    update_scenario_parser.add_argument(
        "--test-file",
        default=None,
        help="Optional test file path to associate with the scenario",
    )

    update_scenarios_parser = subparsers.add_parser(
        "update-scenarios",
        help="Update scenarios for current procedure",
    )
    update_scenarios_parser.add_argument(
        "--scenarios",
        required=True,
        help="JSON string representing the scenarios array with updated status",
    )

    subparsers.add_parser("increment-iteration", help="Increment debug iteration counter")

    subparsers.add_parser("next-procedure", help="Move to the next procedure or complete the run")

    subparsers.add_parser(
        "get-current-procedure",
        help="Extract current procedure and its scenarios from state",
    )

    subparsers.add_parser(
        "get-current-test-files",
        help="Get comma-separated list of test files with ['created', 'failed'] status for current procedure",
    )

    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)

    try:
        if args.command == "init":
            state = init_state(
                _parse_csv_list(args.procedures),
                max_iterations=args.max_iterations,
            )
            _print_state(state)
            return 0

        state = load_state()

        if args.command == "show":
            _print_state(state)
            return 0

        if args.command == "advance":
            state = advance_step(state, StateStep(args.step))
            _print_state(state)
            return 0

        if args.command == "set-plan":
            try:
                plan = json.loads(args.plan)
                if not isinstance(plan, list):
                    raise ValueError("Plan must be a JSON array")
                state = set_plan(state, plan)
                _print_state(state)
                return 0
            except json.JSONDecodeError as error:
                print(f"Invalid JSON: {error}", file=sys.stderr)
                return 1

        if args.command == "update-scenario":
            state = update_scenario_status(
                state,
                scenario_name=args.scenario,
                status=args.status,
                test_file=args.test_file,
            )
            _print_state(state)
            return 0

        if args.command == "update-scenarios":
            try:
                scenarios = json.loads(args.scenarios)
                if not isinstance(scenarios, list):
                    raise ValueError("Scenarios must be a JSON array")
                state = update_scenarios_for_current_procedure(state, scenarios)
                _print_state(state)
                return 0
            except json.JSONDecodeError as error:
                print(f"Invalid JSON: {error}", file=sys.stderr)
                return 1

        if args.command == "increment-iteration":
            state = increment_iteration(state)
            _print_state(state)
            return 0

        if args.command == "next-procedure":
            state = next_procedure(state)
            _print_state(state)
            return 0

        if args.command == "get-current-procedure":
            info = get_current_procedure_info(state)
            if info is None:
                print("No current procedure available", file=sys.stderr)
                return 1
            print(json.dumps(info, ensure_ascii=False, indent=2))
            return 0

        if args.command == "get-current-test-files":
            test_files = get_current_test_files(state)
            # Output as comma-separated list for shell usage
            print(",".join(test_files))
            return 0

        if args.command == "get-iteration-history":
            history = get_iteration_history(state)
            print(json.dumps(history, ensure_ascii=False, indent=2))
            return 0

        if args.command == "add-iteration-history":
            state = add_iteration_history(
                state,
                changes_made=args.changes,
                result=args.result,
            )
            _print_state(state)
            return 0

        if args.command == "clear-iteration-history":
            state = clear_iteration_history(state)
            _print_state(state)
            return 0

        parser.error(f"Unknown command: {args.command}")
        return 1

    except (FileNotFoundError, ValueError) as error:
        print(str(error), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
