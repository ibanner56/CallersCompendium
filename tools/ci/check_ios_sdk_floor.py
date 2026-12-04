#!/usr/bin/env python3
"""Guard: the iOS build uses an iOS SDK at or above App Store Connect's floor.

App Store Connect accepted build 0.11.0 (22001) with warning ITMS-90725: it
was built with the iOS 26.5 SDK, and from April 2027 uploads must be built with
the iOS 27 SDK (Xcode 27) or later. The SDK comes from the runner image's
selected Xcode, not from anything in this repository, so a runner-label change
can move it without a diff that mentions Xcode. This guard turns that into a
build failure instead of an App Store rejection.

``release.yml`` runs it on the iOS leg before the App Store archive, and
``ci.yml`` runs it on the iOS build leg, both with no argument: it then asks
``xcrun --sdk iphoneos --show-sdk-version`` on the runner.

Usage:
    check_ios_sdk_floor.py [sdk_version]

``sdk_version`` exists for ``test_check_ios_sdk_floor.py``, which never runs
``xcrun``.

Exit codes: 0 = at or above the floor, 1 = below, 2 = could not read a version.
"""

from __future__ import annotations

import re
import shutil
import subprocess
import sys

# The lowest iOS SDK major version App Store Connect accepts from April 2027
# (ITMS-90725). Raise it when Apple announces the next floor.
MIN_IOS_SDK_MAJOR = 27

# "27.1", "27", or "26.5.1": the first dotted number in the text.
_SDK_VERSION_RE = re.compile(r"\b(?P<major>\d+)(?:\.\d+){0,2}\b")


def _fail(msg: str, code: int = 2) -> None:
    print(f"::error::{msg}")
    sys.exit(code)


def parse_major(raw: str) -> int | None:
    match = _SDK_VERSION_RE.search(raw)
    return int(match.group("major")) if match else None


def _installed_sdk(argv: list[str]) -> str:
    if len(argv) > 1:
        return argv[1].strip()
    xcrun = shutil.which("xcrun")
    if xcrun is None:
        _fail("xcrun not found on PATH; this guard runs on a macOS runner")
    result = subprocess.run(
        [xcrun, "--sdk", "iphoneos", "--show-sdk-version"],
        capture_output=True,
        text=True,
        check=False,
    )
    if result.returncode != 0:
        _fail(f"xcrun --show-sdk-version failed: {result.stderr.strip()}")
    return result.stdout.strip()


def main(argv: list[str]) -> int:
    raw = _installed_sdk(argv)
    major = parse_major(raw)
    if major is None:
        _fail(f"could not read an iOS SDK version from {raw!r}")
    if major < MIN_IOS_SDK_MAJOR:
        print(
            f"::error::the iOS SDK is {raw}, below the iOS {MIN_IOS_SDK_MAJOR} SDK "
            "App Store Connect requires (ITMS-90725). Build on a runner whose "
            f"selected Xcode ships iOS {MIN_IOS_SDK_MAJOR} or later."
        )
        return 1
    print(f"OK: iOS SDK {raw} meets the iOS {MIN_IOS_SDK_MAJOR} SDK floor")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
