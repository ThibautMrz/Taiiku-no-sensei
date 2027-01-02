#!/usr/bin/env bash
# Installs 1.1 over 1.0 on one simulator, never uninstalled, with fictitious data.
# Usage: run.sh <old products> <new products> <simulator> <work folder>
set -uo pipefail
old="$1" new="$2" udid="$3" work="$4" id=com.thibautmrz.sensei status=0
here="$(cd "$(dirname "$0")" && pwd)"
app() { echo "$1/Debug-iphonesimulator/Sensei.app"; }
version() { /usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" -c "Print CFBundleVersion" "$1/Info.plist" | xargs; }
data() { xcrun simctl get_app_container "$udid" "$id" data; }
support() { echo "$(data)/Library/Application Support"; }
check() { if "${@:2}"; then echo "PASS $1"; else echo "FAIL $1"; status=1; fi; }
start() { # arguments of the app
  xcrun simctl launch "$udid" "$id" "$@" && sleep 25 || { echo "FAIL launch $*"; status=1; }
}
stop() { xcrun simctl terminate "$udid" "$id"; sleep 2; }
store() { # from, to: SQLite keeps two more files
  for s in "" -shm -wal; do rm -f "$2$s"; [ ! -e "$1$s" ] || cp "$1$s" "$2$s"; done
}
uitest() { # products, test
  xcodebuild test-without-building -xctestrun "$(find "$1" -maxdepth 1 -name '*.xctestrun' | head -n 1)" \
    -destination "id=$udid" -only-testing:"SenseiUITests/BackupTests/$2" -parallel-testing-enabled NO \
    -resultBundlePath "$work/iPad-$2.xcresult" > "$work/iPad-$2.log" 2>&1
  local code=$?
  # A name that finds no test also ends well.
  [ "$code" = 0 ] && grep -q "$2\]' passed" "$work/iPad-$2.log"
}

echo "old: $(version "$(app "$old")"), new: $(version "$(app "$new")")"
xcrun simctl install "$udid" "$(app "$old")"
for mode in demo demo-years demo-long demo-planning; do
  start "-$mode" -demo-today 2026-12-15; stop
  store "$(support)/SenseiDemo.store" "$work/$mode.store"
done
# The real database of 1.0, opened once by 1.0 itself.
store "$work/demo-planning.store" "$(support)/Sensei.store"
start; xcrun simctl io "$udid" screenshot "$work/report/iPad-maj-0-ancienne.png"; stop
store "$(support)/Sensei.store" "$work/real-before.store"
check "1.0 writes its backup" uitest "$old" testUpdate1WritesTheOldData
cp "$(data)/tmp/Demo.senseibackup" "$work/old.senseibackup" && ls -l "$work/old.senseibackup"
store "$(support)/SenseiDemo.store" "$work/demo-before.store"

xcrun simctl install "$udid" "$(app "$new")"
echo "installed now: $(version "$(xcrun simctl get_app_container "$udid" "$id" app)")"
start; xcrun simctl io "$udid" screenshot "$work/report/iPad-maj-1-nouvelle.png"; stop
store "$(support)/Sensei.store" "$work/real-after.store"
check "real database kept" python3 -I "$here/compare.py" "$work/real-before.store" "$work/real-after.store"
check "1.1 opens the database of 1.0" uitest "$new" testUpdate2KeepsTheData
mkdir -p "$(data)/tmp"; cp "$work/old.senseibackup" "$(data)/tmp/Demo.senseibackup"
check "1.1 restores the backup of 1.0" uitest "$new" testUpdate3RestoresTheOldBackup
for mode in demo demo-years demo-long; do
  store "$work/$mode.store" "$(support)/Sensei.store"
  start; stop
  store "$(support)/Sensei.store" "$work/$mode-after.store"
  check "$mode kept" python3 -I "$here/compare.py" "$work/$mode.store" "$work/$mode-after.store"
done
exit "$status"
