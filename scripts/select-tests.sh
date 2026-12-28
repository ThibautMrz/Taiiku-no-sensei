#!/usr/bin/env bash
# Chooses the tests app.yml runs. A push to ci/only-<UITestClass> runs the unit
# tests and that UI test class only; anything else runs everything. Prints the
# class, or nothing for everything.
# Usage: select-tests.sh <event name> <branch name>
set -euo pipefail
export LC_ALL=C

event="${1:-}"
branch="${2:-}"
[[ "$event" == push && "$branch" == ci/only-* ]] || exit 0

class="${branch#ci/only-}"
if [[ ! "$class" =~ ^[A-Za-z0-9]+$ ]]; then
  echo "::error::Branch $branch: after ci/only- comes a UI test class name, letters and digits only." >&2
  exit 1
fi
# Compared with the listing, as the disk of a Mac ignores the case of a name.
if ! ls "$(dirname "$0")/../AppUITests" | grep -qxF "$class.swift"; then
  echo "::error::Branch $branch: there is no file AppUITests/$class.swift." >&2
  exit 1
fi
if ! grep -qE '^[[:space:]]*func test[A-Za-z0-9_]*\(' "$(dirname "$0")/../AppUITests/$class.swift"; then
  echo "::error::Branch $branch: AppUITests/$class.swift contains no test." >&2
  exit 1
fi
echo "$class"
