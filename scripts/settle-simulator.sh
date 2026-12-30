#!/usr/bin/env bash
# Starts the simulator and waits until its first start is really over. For minutes
# after it says it is ready, a new simulator keeps the whole Mac busy, and an app
# tested meanwhile is too slow to answer.
# Usage: settle-simulator.sh <simulator id> <output folder>
set -uo pipefail

udid="$1"
out="$2"
quiet=15      # load over one minute; it goes above 500 during the start
longest=1200  # seconds, then the tests start anyway and the log says so

state() {
  echo "$(date -u +%T) load=$(sysctl -n vm.loadavg) swap=$(sysctl -n vm.swapusage)"
}
# What keeps the Mac busy.
busiest() {
  ps -Aro %cpu,rss,comm | awk 'NR <= 7 { n = split($3, part, "/"); print "   ", $1, int($2 / 1024) "M", part[n] }'
}

{
  echo "cpus=$(sysctl -n hw.ncpu) memory=$(($(sysctl -n hw.memsize) / 1073741824))G"
  state
  xcrun simctl boot "$udid"
  xcrun simctl bootstatus "$udid" -b | tail -n 1
  start=$SECONDS
  calm=0
  while [ "$calm" -lt 2 ]; do
    state
    busiest
    load="$(sysctl -n vm.loadavg | awk '{ print int($2) }')"
    if [ "$load" -lt "$quiet" ]; then calm=$((calm + 1)); else calm=0; fi
    if [ $((SECONDS - start)) -gt "$longest" ]; then
      echo "NOT SETTLED after $longest seconds"
      break
    fi
    sleep 20
  done
  echo "ready after $((SECONDS - start)) seconds"
} 2>&1 | tee "$out/settle.txt"
