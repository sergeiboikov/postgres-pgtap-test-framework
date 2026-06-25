#!/usr/bin/env python3
"""Parse trace.txt and extract failed unit tests with authors."""

import re
import subprocess
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path


input_file_name = "trace.txt"
output_file_name = "failed_unit_tests.txt"


def get_author_for_file(file_path: str, unit_test_path: Path) -> tuple[str, str]:
    """Get the first author (oldest commit) for a file using git log.

    Returns:
        Tuple of (file_path, author)
    """
    # Remove leading slash for relative path
    relative_path = file_path.lstrip("/")
    
    try:
        # Get the author of the commit that added the file
        result = subprocess.run(
            ["git", "log", "--diff-filter=A", "--format=%an", "-n", "1", "--", relative_path],
            cwd=unit_test_path,
            capture_output=True,
            text=True,
            encoding="utf-8",
            timeout=10
        )
        author = result.stdout.strip()
        
        return (file_path, author if author else "unknown")
    except (subprocess.TimeoutExpired, Exception):
        return (file_path, "unknown")


def parse_failed_tests(input_file: Path) -> list[str]:
    """Parse trace.txt and extract unique failed SQL file paths.
    
    Handles two failure formats:
    1. Summary format: /path/to/test.sql (Wstat: 0 Tests: 4 Failed: 3)
    2. Dubious format: /path/to/test.sql ... followed by "Dubious, test returned"
    
    Excludes commented tests (with "No subtests run")
    
    Returns:
        List of unique file paths that failed
    """
    # Pattern 1: Match summary lines like: /path/to/test.sql (Wstat: 0 Tests: 4 Failed: 3)
    summary_pattern = re.compile(r"^(/[^\s]+\.sql)\s+\(Wstat:.*Tests:\s*(\d+)\s+Failed:\s*(\d+)")
    # Pattern 2: Match dubious test lines like: /path/to/test.sql ... (followed by "Dubious, test returned")
    dubious_pattern = re.compile(r"^(/[^\s]+\.sql)\s+\.+")
    
    seen_files: set[str] = set()
    unique_files: list[str] = []
    
    with open(input_file, "r", encoding="utf-8") as f:
        lines = f.readlines()
    
    for i, line in enumerate(lines):
        # Check for summary format
        match = summary_pattern.match(line)
        if match:
            file_path = match.group(1)
            tests_count = int(match.group(2))
            failed_count = int(match.group(3))
            
            # Skip tests with no subtests run (Tests: 0 Failed: 0)
            if tests_count == 0 and failed_count == 0:
                continue
            
            if file_path not in seen_files:
                seen_files.add(file_path)
                unique_files.append(file_path)
            continue
        
        # Check for dubious format
        match = dubious_pattern.match(line)
        if match:
            file_path = match.group(1)
            # Check if next line contains "Dubious, test returned"
            if i + 1 < len(lines) and "Dubious, test returned" in lines[i + 1]:
                if file_path not in seen_files:
                    seen_files.add(file_path)
                    unique_files.append(file_path)

    return unique_files


def fetch_authors(files: list[str], unit_test_path: Path, max_workers: int = 8) -> list[tuple[str, str]]:
    """Fetch authors for multiple files in parallel.
    
    Args:
        files: List of file paths to get authors for
        unit_test_path: Working directory for git commands
        max_workers: Maximum number of parallel threads
        
    Returns:
        List of (file_path, author) tuples in the same order as input files
    """
    results_map: dict[str, str] = {}
    
    with ThreadPoolExecutor(max_workers=max_workers) as executor:
        # Submit all tasks
        future_to_file = {
            executor.submit(get_author_for_file, file_path, unit_test_path): file_path
            for file_path in files
        }
        
        # Collect results as they complete
        for future in as_completed(future_to_file):
            file_path, author = future.result()
            results_map[file_path] = author
    
    # Return results in original order
    return [(file_path, results_map[file_path]) for file_path in files]


def main():
    script_dir = Path(__file__).parent
    unit_test_path = script_dir.parent.parent
    
    input_file = unit_test_path / "logs" / input_file_name
    output_file = unit_test_path / "logs" / output_file_name
    
    print(f"Search for failed unit tests in the file: {input_file}...")
    
    # Check if input file exists
    if not input_file.is_file():
        print(f"Input file not found: {input_file}")
        return 1
    
    # Parse failed tests from trace.txt
    print("Parsing failed tests...")
    failed_files = parse_failed_tests(input_file)
    print(f"Found {len(failed_files)} unique failed test files")
    
    if not failed_files:
        # Write empty result
        with open(output_file, "w", encoding="utf-8") as f:
            f.write("unit_test;author\n")
        print(f"No failed tests found. Empty report saved to: {output_file}")
        return 0
    
    # Fetch authors in parallel
    print(f"Fetching authors for {len(failed_files)} files...")
    results = fetch_authors(failed_files, unit_test_path)
    
    # Write results to file using list join
    csv_lines = ["unit_test;author"]
    for file_path, author in results:
        csv_lines.append(f"{file_path};{author}")
    
    with open(output_file, "w", encoding="utf-8") as f:
        f.write("\n".join(csv_lines) + "\n")
    
    print(f"Failed unit tests report saved to: {output_file}")
    return 0


if __name__ == "__main__":
    exit(main())
