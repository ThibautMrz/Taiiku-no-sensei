#!/usr/bin/env bash
# Chooses the tests app.yml runs. A push to ci/only-<UITestClass> runs the unit
# tests and that UI test class only; ci/ipad-<UITestClass> runs them on the iPad
# only; ci/unit runs the unit tests alone, on the iPad only, and so does a pull
# request; anything else runs everything. An agent puts its name first, as in
# ci/claude/unit, so that two of them never overwrite each other's branch. Prints the class, followed by " iPad" for the iPad only, or "-" in
# place of the class for no UI test, or nothing for everything.
# Usage: select-tests.sh <event name> <branch name>
set -euo pipefail
export LC_ALL=C

event="${1:-}"
branch="${2:-}"
if [[ "$event" == push && "$branch" =~ ^ci/(claude|crapaud)/(.+)$ ]]; then
  branch="ci/${BASH_REMATCH[2]}"
fi
if [[ "$event" == pull_request || ("$event" == push && "$branch" == ci/unit) ]]; then
  echo "- iPad"
  exit 0
fi
[[ "$event" == push && "$branch" =~ ^ci/(only|ipad)- ]] || exit 0

prefix="${BASH_REMATCH[0]}"
class="${branch#"$prefix"}"
if [[ ! "$class" =~ ^[A-Za-z0-9]+$ ]]; then
  echo "::error::Branch $branch: after $prefix comes a UI test class name, letters and digits only." >&2
  exit 1
fi
# Compared with the listing, as the disk of a Mac ignores the case of a name.
if ! ls "$(dirname "$0")/../AppUITests" | grep -qxF "$class.swift"; then
  echo "::error::Branch $branch: there is no file AppUITests/$class.swift." >&2
  exit 1
fi
if ! grep -qE '^[[:space:]A-Za-z0-9_@]*func test[A-Za-z0-9_]*\(' "$(dirname "$0")/../AppUITests/$class.swift"; then
  echo "::error::Branch $branch: AppUITests/$class.swift contains no test." >&2
  exit 1
fi
if [[ "$prefix" == ci/ipad- ]]; then
  echo "$class iPad"
else
  echo "$class"
fi
