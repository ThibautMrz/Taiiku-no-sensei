#!/usr/bin/env bash
# Gathers the captures and a short failure summary into one folder.
# Usage: ci-report.sh <work folder> <output folder>
# The work folder holds build.log, <device>.log and <device>.xcresult.
set -uo pipefail

work="$1"
out="$2"
scripts="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$out"
summary="$out/summary.txt"
: > "$summary"

echo "Compiler and build errors:" >> "$summary"
errors="$(cat "$work"/*.log 2>/dev/null | grep -E '(^|: |^xcodebuild: )(fatal )?error:' | sort -u | head -n 40)"
echo "${errors:-none}" >> "$summary"

# XcodeGen says "Created project" when it succeeds.
if [ -f "$work/generate.log" ] && ! grep -q "Created project" "$work/generate.log"; then
  echo >> "$summary"
  echo "XcodeGen failed, end of generate.log:" >> "$summary"
  tail -n 20 "$work/generate.log" >> "$summary"
fi

for device in iPad iPhone; do
  result="$work/$device.xcresult"
  echo >> "$summary"
  echo "== $device ==" >> "$summary"
  if [ ! -d "$result" ]; then
    echo "not run" >> "$summary"
    continue
  fi
  xcrun xcresulttool get test-results summary --path "$result" |
    python3 -I -c '
import json, sys

data = json.load(sys.stdin)
print("result: {} ({} passed, {} failed, {} skipped)".format(
    data.get("result"), data.get("passedTests"), data.get("failedTests"), data.get("skippedTests")))
for failure in data.get("testFailures", []):
    print("FAILED {} / {}: {}".format(
        failure.get("targetName"), failure.get("testName"), failure.get("failureText", "")[:500]))
' >> "$summary" || echo "could not read the test result" >> "$summary"
  xcrun xcresulttool export attachments --path "$result" --output-path "$work/$device-attachments" &&
    python3 -I "$scripts/export-captures.py" "$work/$device-attachments" "$device" "$out" >> "$summary" ||
    echo "could not export the captures" >> "$summary"
done

cat "$summary"
