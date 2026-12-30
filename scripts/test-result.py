#!/usr/bin/env python3
"""One line about a test result, separated by tabs: device, class, result, passed,
failed, skipped, load before, load after, minutes. Then a line for each failure.

Fails when nothing was tested: a class without any test must not look green.

Usage: test-result.py <xcresult> <device> <class> <load before> <load after> <minutes>
"""

import json
import subprocess
import sys


def main(path: str, device: str, name: str, *numbers: str) -> int:
    command = ["xcrun", "xcresulttool", "get", "test-results", "summary", "--path", path]
    try:
        data = json.loads(subprocess.run(command, check=True, stdout=subprocess.PIPE).stdout)
    except (subprocess.CalledProcessError, ValueError):
        print("\t".join([device, name, "NO RESULT", "0", "0", "0", *numbers]))
        return 1
    passed, failed = data.get("passedTests", 0), data.get("failedTests", 0)
    result = data.get("result", "?") if passed + failed else "NO TEST"
    print("\t".join(map(str, [device, name, result, passed, failed, data.get("skippedTests", 0), *numbers])))
    for failure in data.get("testFailures", []):
        text = " ".join(failure.get("failureText", "").split())[:500]
        print("\t".join([device, name, "FAILED", failure.get("testName", "?"), text]))
    return 0 if result == "Passed" else 1


if __name__ == "__main__":
    if len(sys.argv) != 7:
        sys.exit(__doc__)
    sys.exit(main(*sys.argv[1:]))
