#!/usr/bin/env python3
"""Copies the PNG attachments of a test result into one folder.

Reads the folder written by `xcrun xcresulttool export attachments` and names
each picture `<device>-<capture name>.png`. Xcode keeps the recording of the screen
and the list of what was on it for a failed test only: they are copied too, as
`failed-<device>-<test>`.

Usage: export-captures.py <export folder> <device> <output folder>
"""

import json
import re
import shutil
import sys
from pathlib import Path

# Xcode appends "_<index>_<UUID>" to the name given to an attachment.
SUFFIX = re.compile(r"_\d+_[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}$")


def unused(target: Path) -> Path:
    """The same path, with a number when a file already has it."""
    path, index = target, 2
    while path.exists():
        path = target.with_stem(f"{target.stem}-{index}")
        index += 1
    return path


def export(source: Path, device: str, destination: Path) -> int:
    manifest = json.loads((source / "manifest.json").read_text())
    destination.mkdir(parents=True, exist_ok=True)
    count = 0
    for test in manifest:
        for attachment in test.get("attachments", []):
            exported = source / attachment["exportedFileName"]
            if exported.suffix.lower() in (".mp4", ".txt"):
                test_name = re.sub(r"[^\w.-]+", "-", test.get("testIdentifier", "test")).strip("-")
                shutil.copyfile(exported, unused(destination / f"failed-{device}-{test_name}{exported.suffix}"))
                continue
            if exported.suffix.lower() != ".png":
                continue
            human = attachment.get("suggestedHumanReadableName") or exported.name
            name = SUFFIX.sub("", Path(human).stem)
            name = re.sub(r"[^\w.-]+", "-", name)
            shutil.copyfile(exported, unused(destination / f"{device}-{name}.png"))
            count += 1
    return count


if __name__ == "__main__":
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    total = export(Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3]))
    print(f"{total} capture(s) from {sys.argv[2]}")
