#!/usr/bin/env bash
# Gathers the captures of one Mac, and the errors of its logs, into one folder.
# Usage: ci-report.sh <work folder> <output folder>
# The work folder holds <device>-<class>.log and <device>-<class>.xcresult.
set -uo pipefail

work="$1"
out="$2"
scripts="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$out"

errors="$(cat "$work"/*.log 2>/dev/null | grep -E '(^|: |^xcodebuild: )(fatal )?error:' | sort -u | head -n 40)"
[ -z "$errors" ] || echo "$errors" > "$out/errors.txt"
grep -h "FULL YEAR" "$work"/*.log > "$out/full-year.txt" 2>/dev/null || rm -f "$out/full-year.txt"
cp "$work/results.tsv" "$out/" 2>/dev/null

for result in "$work"/*.xcresult; do
  [ -d "$result" ] || continue
  name="$(basename "$result" .xcresult)"
  xcrun xcresulttool export attachments --path "$result" --output-path "$work/$name-attachments" >/dev/null &&
    python3 -I "$scripts/export-captures.py" "$work/$name-attachments" "${name%%-*}" "$out" ||
    echo "could not export the captures of $name" | tee -a "$out/errors.txt"
done
