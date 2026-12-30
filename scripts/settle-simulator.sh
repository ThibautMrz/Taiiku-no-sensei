#!/usr/bin/env bash
# Starts the simulator and waits until its first start is really over. For minutes
# after it says it is ready, a new simulator keeps the whole Mac busy, and an app
# tested meanwhile is too slow to answer.
# Usage: settle-simulator.sh <simulator id> <output folder>
set -uo pipefail

udid="$1"
out="$2"
quiet=70      # percent of the processor time that must be free, twice in a row
longest=1200  # seconds, then the tests start anyway and the log says so

# Background services of the simulator that the app never uses: the analysis of the
# sample photos, push messages, Siri and its suggestions. Left alone, the analysis
# begins minutes after the start and takes two of the three processors.
unused="mediaanalysisd photoanalysisd apsd assistantd siriactionsd spotlightknowledged"

# Free processor time over 5 seconds. The load average is not used to decide: it
# falls only minutes after the work has ended.
top_now() { top -l 2 -s 5 -n 6 -o cpu -stats command,cpu,mem | awk '/^Processes/ { n++ } n == 2'; }
state() {
  echo "$(date -u +%T) load=$(sysctl -n vm.loadavg) swap=$(sysctl -n vm.swapusage)"
}

{
  echo "cpus=$(sysctl -n hw.ncpu) memory=$(($(sysctl -n hw.memsize) / 1073741824))G"
  state
  xcrun simctl boot "$udid"
  xcrun simctl bootstatus "$udid" -b | tail -n 1
  for service in $unused; do
    for action in disable bootout; do
      xcrun simctl spawn "$udid" launchctl "$action" "user/foreground/com.apple.$service" \
        || echo "$action $service: failed"
    done
  done
  state
  start=$SECONDS
  calm=0
  while [ "$calm" -lt 2 ]; do
    state
    now="$(top_now)"
    idle="$(echo "$now" | awk '/^CPU usage/ { print int($7) }')"
    echo "    ${idle:-0}% free"
    echo "$now" | tail -n 6 | sed 's/^/    /'
    if [ "${idle:-0}" -ge "$quiet" ]; then calm=$((calm + 1)); else calm=0; fi
    if [ $((SECONDS - start)) -gt "$longest" ]; then
      echo "NOT SETTLED after $longest seconds"
      break
    fi
    sleep 10
  done
  echo "ready after $((SECONDS - start)) seconds"
} 2>&1 | tee "$out/settle.txt"
