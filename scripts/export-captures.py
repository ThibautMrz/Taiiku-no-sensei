#!/usr/bin/env python3
"""Copies the PNG attachments of a test result into one folder.

Reads the folder written by `xcrun xcresulttool export attachments` and names
each picture `<device>-<capture name>.png`.

Usage: export-captures.py <export folder> <device> <output folder>
"""

import json
import re
import shutil
import sys
from pathlib import Path

# Xcode appends "_<index>_<UUID>" to the name given to an attachment.
SUFFIX = re.compile(r"_\d+_[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}$")


def export(source: Path, device: str, destination: Path) -> int:
    manifest = json.loads((source / "manifest.json").read_text())
    destination.mkdir(parents=True, exist_ok=True)
    count = 0
    for test in manifest:
        for attachment in test.get("attachments", []):
            exported = source / attachment["exportedFileName"]
            human = attachment.get("suggestedHumanReadableName") or exported.name
            if exported.suffix.lower() in (".txt", ".mp4"):
                shutil.copyfile(exported, destination / ("evidence-" + re.sub(r"[^\w.-]+", "-", human)[:80] + exported.suffix))
                continue
            if exported.suffix.lower() != ".png":
                continue
            name = SUFFIX.sub("", Path(human).stem)
            name = re.sub(r"[^\w.-]+", "-", name)
            target = destination / f"{device}-{name}.png"
            index = 2
            while target.exists():
                target = destination / f"{device}-{name}-{index}.png"
                index += 1
            shutil.copyfile(exported, target)
            count += 1
    return count


if __name__ == "__main__":
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    total = export(Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3]))
    print(f"{total} capture(s) from {sys.argv[2]}")
    if total == 0:
        print(f"WARNING: no capture found for {sys.argv[2]}")
