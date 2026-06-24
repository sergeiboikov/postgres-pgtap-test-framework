#!/usr/bin/env python3
"""Parse Piggly coverage report and extract procedures with least coverage."""

import re
import json
import argparse
from pathlib import Path


html_report_file_name = "index.html"
output_report_file_name = "report_least_coverage_procedures.json"


def parse_html_coverage(html_path: Path) -> list[dict]:
    """Parse HTML coverage report and extract procedure data.
    
    Returns:
        List of dicts with keys: procedure, lines, line_coverage
    """
    procedures: list[dict] = []
    
    with open(html_path, "r", encoding="utf-8") as f:
        content = f.read()
    
    # Patterns for extracting data from HTML table rows
    row_pattern = r'<tr class="(?:even|odd)">.*?</tr>'
    file_pattern = r'<td class="file"><a href="[^"]*">([^<]+)</a></td>'
    count_pattern = r'<td class="count">([0-9]+)</td>'
    num_pattern = r'<td class="num">([0-9.]+)%'
    
    for row in re.findall(row_pattern, content, re.DOTALL):
        # Normalize whitespace in row
        row = re.sub(r">[\s\n]*<", "><", row)
        
        # Extract procedure name
        file_match = re.search(file_pattern, row)
        if not file_match:
            continue
        
        proc_name = file_match.group(1)
        
        # Extract schema
        if "." not in proc_name:
            continue
        
        # Extract line count (first count match is lines)
        count_matches = re.findall(count_pattern, row)
        if not count_matches:
            continue
        
        total_lines = int(count_matches[0])
        
        # Extract line coverage percentage (first num match is line coverage)
        num_matches = re.findall(num_pattern, row)
        if not num_matches:
            continue
        
        line_coverage = float(num_matches[0])
        
        procedures.append({
            "procedure": proc_name,
            "lines": total_lines,
            "line_coverage": line_coverage
        })
    
    return procedures


def filter_and_sort_procedures(
    procedures: list[dict],
    lines_threshold: int,
    line_coverage_threshold: float,
    procedures_count: int
) -> list[dict]:
    """Filter procedures by thresholds and sort by line coverage.
    
    Args:
        procedures: List of procedure dicts
        lines_threshold: Filter procedures with lines <= threshold
        line_coverage_threshold: Filter procedures with line coverage <= threshold
        procedures_count: Maximum number of procedures to return
    
    Returns:
        Filtered and sorted list of procedures
    """
    # Filter by thresholds
    filtered = [
        p for p in procedures
        if p["lines"] <= lines_threshold and p["line_coverage"] <= line_coverage_threshold
    ]
    
    # Sort by lines ascending, then by line coverage ascending
    sorted_procedures = sorted(filtered, key=lambda p: (p["lines"], p["line_coverage"]))
    
    # Limit to procedures_count
    return sorted_procedures[:procedures_count]


def main():
    """Parse coverage report and generate least coverage procedures report."""
    parser = argparse.ArgumentParser(
        description="Extract procedures with least coverage from Piggly report"
    )
    parser.add_argument(
        "--lines-threshold",
        type=int,
        required=True,
        help="Filter procedures with lines <= threshold"
    )
    parser.add_argument(
        "--line-coverage-threshold",
        type=float,
        required=True,
        help="Filter procedures with line coverage <= threshold"
    )
    parser.add_argument(
        "--procedures-count",
        type=int,
        required=True,
        help="Maximum number of procedures in output"
    )
    
    args = parser.parse_args()
    
    script_dir = Path(__file__).parent
    unit_test_path = script_dir.parent.parent
    
    html_path = unit_test_path / "piggly" / "reports" / html_report_file_name
    output_path = unit_test_path / "piggly" / "reports" / output_report_file_name
    
    # Parse HTML and extract procedure data
    procedures = parse_html_coverage(html_path)
    
    # Filter and sort procedures
    filtered_procedures = filter_and_sort_procedures(
        procedures,
        args.lines_threshold,
        args.line_coverage_threshold,
        args.procedures_count
    )
    
    # Write to JSON
    output_data = {
        "procedures": [
            {
                "procedure_name": proc["procedure"],
                "lines": proc["lines"],
                "line_coverage": round(proc["line_coverage"], 2)
            }
            for proc in filtered_procedures
        ]
    }
    
    with open(output_path, "w", encoding="utf-8") as f:
        json.dump(output_data, f, indent=2)
    
    print(f"Least coverage procedures report saved to: {output_path}")
    print(f"Found {len(filtered_procedures)} procedures matching criteria")


if __name__ == "__main__":
    main()
