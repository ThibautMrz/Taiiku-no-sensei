#!/usr/bin/env bash
# Prints the identifier of the first available simulator of a family,
# looking at the newest iOS runtime first.
# Usage: pick-simulator.sh <iPad|iPhone>
set -euo pipefail

family="${1:-}"
case "$family" in
  iPad | iPhone) ;;
  *)
    echo "usage: $0 <iPad|iPhone>" >&2
    exit 2
    ;;
esac

devices="$(xcrun simctl list devices available -j)"

DEVICES="$devices" python3 -I - "$family" <<'PY'
import json
import os
import re
import sys

family = sys.argv[1]
runtimes = []
for runtime, devices in json.loads(os.environ["DEVICES"])["devices"].items():
    match = re.search(r"SimRuntime\.iOS-([\d-]+)$", runtime)
    if match:
        version = tuple(int(part) for part in match.group(1).split("-"))
        runtimes.append((version, devices))

for _, devices in sorted(runtimes, key=lambda item: item[0], reverse=True):
    for device in devices:
        if device["name"].startswith(family) and device.get("isAvailable", True):
            print(device["udid"])
            sys.exit(0)

sys.exit(f"no available {family} simulator")
PY
