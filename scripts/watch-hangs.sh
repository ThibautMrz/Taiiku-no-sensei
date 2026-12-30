#!/usr/bin/env bash
# Runs beside the tests. Every 10 seconds, writes the processor time of the app and
# the load of the Mac. When the app keeps the processor busy for 40 seconds, it
# also writes what its threads are doing: tests failed because the app no longer
# answered, and nothing told why.
# Usage: watch-hangs.sh <output folder>
set -uo pipefail

out="$1"
last_pid="" last=0 busy=0 written=0
while sleep 10; do
  pid="$(pgrep -n -x Sensei)" || { busy=0; continue; }
  # Processor time used since the start, in seconds, from [[hours:]minutes:]seconds.
  used="$(ps -o time= -p "$pid" | awk -F: '{ t = 0; for (i = 1; i <= NF; i++) t = t * 60 + $i; print int(t) }')"
  # Little time for the app and a high load: a slow Mac. Little time and a low load: it waits.
  echo "$(date -u +%T) pid=$pid cpu=${used:-?} load=$(sysctl -n vm.loadavg) swap=$(sysctl -n vm.swapusage | awk '{ print $6 }')" >> "$out/watch.txt"
  if [ "$pid" = "$last_pid" ] && [ "$((${used:-0} - last))" -ge 6 ]; then busy=$((busy + 1)); else busy=0; fi
  last_pid="$pid" last="${used:-0}"
  if [ "$busy" -ge 4 ] && [ "$written" -lt 3 ]; then
    written=$((written + 1)) busy=0
    sample "$pid" 2 -file "$out/hang-$written.txt" >/dev/null 2>&1
    date -u >> "$out/hang-$written.txt"
  fi
done
