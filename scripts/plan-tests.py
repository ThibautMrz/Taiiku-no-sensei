#!/usr/bin/env python3
"""Shares the tests between several Macs, as a matrix for app.yml.

select-tests.sh chooses the tests; this script only shares them. Each job has one
device: an iPad and an iPhone on the same Mac slow each other down. The classes
are read from AppUITests, so that a new one is never forgotten.

Usage: plan-tests.py <event name> <branch name>
Prints the lines matrix=, release= and tests= for GITHUB_OUTPUT.
"""

import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GROUPS = 3
# Minutes, only to give the groups about the same work.
MINUTES = {
    "RosterTests": 17, "BackupTests": 16, "BoardTests": 13, "StudentCardTests": 11,
    "LockTests": 8, "SequenceTests": 8, "HomeTests": 7, "FullLessonTests": 5, "PlanningTests": 12,
    "AssessmentTests": 5, "FieldTests": 5, "LibraryUITests": 5, "BannerTests": 4, "ScreenshotTests": 2,
}


def ui_classes(folder: Path = ROOT / "AppUITests") -> list[str]:
    """Every subclass of UITestCase. A file without any, or a class without a test, is an
    error: it would be left out and nobody would know."""
    names = []
    for file in sorted(folder.glob("*.swift")):
        if file.name == "UITestCase.swift":
            continue
        # The text of each class goes on until the next one.
        parts = re.split(r"^[\w@ ]*\bclass\s+(\w+)\s*:\s*(?:UITestCase|XCTestCase)\b", file.read_text(), flags=re.M)
        found = list(zip(parts[1::2], parts[2::2]))
        if not found:
            sys.exit(f"::error::{file.name} has no subclass of UITestCase.")
        for name, text in found:
            if not re.search(r"^[\w@ ]*\bfunc test\w*\(", text, re.M):
                sys.exit(f"::error::The class {name} of {file.name} has no test.")
            names.append(name)
    return names


def groups(classes: list[str]) -> list[list[str]]:
    """The longest first, each to the group with the least work."""
    shares: list[list[str]] = [[] for _ in range(GROUPS)]
    work = [0] * GROUPS
    for name in sorted(classes, key=lambda c: (-MINUTES.get(c, 8), c)):
        index = work.index(min(work))
        shares[index].append(name)
        work[index] += MINUTES.get(name, 8)
    return shares


def main(event: str, branch: str) -> None:
    selection = subprocess.run(
        [str(ROOT / "scripts/select-tests.sh"), event, branch], check=True, stdout=subprocess.PIPE, text=True
    ).stdout.strip()
    name, _, device = selection.partition(" ")
    devices = [device] if device else ["iPad", "iPhone"]
    if name == "-":
        shares, text = [[]], "unit tests only, on the iPad only, then the Release build"
    elif name:
        shares = [[name]]
        text = f"unit tests and UI test class {name} only" + (", on the iPad only" if device else "")
    else:
        shares, text = groups(ui_classes()), "all"
    # The unit tests run once on each device, in its first group.
    include = [
        {"device": d, "group": i + 1, "classes": " ".join((["unit"] if i == 0 else []) + share)}
        for i, share in enumerate(shares)
        for d in devices
    ]
    print("matrix=" + json.dumps({"include": include}))
    # The complete series checks the Release build too.
    print("release=" + ("true" if name in ("-", "") else "false"))
    print("tests=" + text)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
