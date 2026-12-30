#!/usr/bin/env bash
# Runs the unit tests and the UI test classes one after the other on a simulator
# already started, and writes one line for each in results.tsv. A failure does not
# stop the ones after it.
# Usage: run-tests.sh <device name> <simulator id> <work folder> <unit|UITestClass>...
# The work folder holds derived/, with the app built for testing.
set -uo pipefail

device="$1"
udid="$2"
work="$3"
shift 3
scripts="$(cd "$(dirname "$0")" && pwd)"
run="$(find "$work/derived/Build/Products" -maxdepth 1 -name '*.xctestrun' | head -n 1)"
[ -n "$run" ] || { echo "error: no .xctestrun file"; exit 1; }
load() { sysctl -n vm.loadavg | awk '{ print $2 }'; }

status=0
for class in "$@"; do
  target="SenseiUITests/$class"
  [ "$class" = unit ] && target=SenseiTests
  before="$(load)"
  start=$SECONDS
  echo "== $class on $device, load $before"
  xcodebuild test-without-building -xctestrun "$run" -destination "id=$udid" \
    -only-testing:"$target" -parallel-testing-enabled NO \
    -resultBundlePath "$work/$device-$class.xcresult" 2>&1 | tee "$work/$device-$class.log" || status=1
  python3 -I "$scripts/test-result.py" "$work/$device-$class.xcresult" "$device" "$class" \
    "$before" "$(load)" "$(((SECONDS - start + 30) / 60))" >> "$work/results.tsv" || status=1
done
exit "$status"
