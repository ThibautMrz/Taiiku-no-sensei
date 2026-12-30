#!/usr/bin/env python3
"""Writes the summary of a whole run from the results of all its Macs.

Usage: summary.py <folder with one folder per job> <matrix, in JSON>
Prints a table in Markdown. Fails when a test failed, or when a class of the
matrix has no result on its device.
"""

import json
import sys
from pathlib import Path


def main(folder: str, matrix: str) -> int:
    rows, failures = {}, []
    for file in sorted(Path(folder).glob("*/results.tsv")):
        for line in file.read_text().splitlines():
            parts = line.split("\t")
            if parts[2] == "FAILED":
                failures.append(f"FAILED {parts[0]} {parts[1]} / {parts[3]}: {parts[4]}")
            else:
                rows[parts[0], parts[1]] = parts[2:]
    print("| Class | Device | Result | Passed | Failed | Skipped | Load before | Load after | Minutes |")
    print("| --- | --- | --- | --- | --- | --- | --- | --- | --- |")
    is_green = True
    expected = [(job["device"], name) for job in json.loads(matrix)["include"] for name in job["classes"].split()]
    for device, name in sorted(expected, key=lambda e: (e[1] != "unit", e[1], e[0])):
        row = rows.get((device, name), ["NOT RUN"] + [""] * 6)
        is_green = is_green and row[0] == "Passed"
        print(f"| {name} | {device} | " + " | ".join(row) + " |")
    print()
    print("\n".join(failures) or "no failure")
    return 0 if is_green else 1


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1], sys.argv[2]))
