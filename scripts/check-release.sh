#!/usr/bin/env bash
# Checks that the Release app holds nothing of the demo. The same words are first
# looked for in the Debug app, where they must be: a word that is never found
# would prove nothing.
# Usage: check-release.sh <Debug .app> <Release .app>
set -euo pipefail
export LC_ALL=C

debug="$1"
release="$2"
# Types of App/Demo and texts of the demo data. An optimized build keeps a text of
# 15 bytes or less inside the code, where it cannot be found: "-demo-lesson" alone
# would never be seen, so longer ones stand beside it.
words=(DemoData DemoAuthenticator DemoLock DemoBackupFile "Groupe badminton" -demo-lesson)

# The tests are inside the Debug app, in PlugIns.
holds() {
  [ -n "$(find "$1" -name PlugIns -prune -o -type f -exec grep -alF -e "$2" {} +)" ]
}

[ -d "$debug" ] && [ -d "$release" ] || { echo "error: an app is missing: $debug, $release"; exit 1; }
status=0
for word in "${words[@]}"; do
  if ! holds "$debug" "$word"; then
    echo "error: \"$word\" is not in the Debug app: this check no longer proves anything"
    status=1
  fi
  if holds "$release" "$word"; then
    echo "error: the Release app holds \"$word\""
    status=1
  fi
done
[ "$status" -eq 0 ] && echo "Release app: nothing of the demo in it (${#words[@]} words looked for)"
exit "$status"
