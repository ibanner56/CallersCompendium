#!/usr/bin/env bash
# Makes sure `unzip` is on PATH for the steps after this one.
#
# subosito/flutter-action unpacks the Flutter SDK with `unzip` on Windows, but
# only when its cache misses (a new Flutter version). The windows-2025 runner
# image CI ran on in December 2026 (version 20261207.335.1) had no `unzip`, so
# the first Windows build on Flutter 3.50.2 failed with "unzip: command not
# found" (#2702). When `unzip` is missing, this puts unzip_via_7z.sh on PATH
# under that name, or fails if 7-Zip is missing too. Runs in the Windows legs of
# ci.yml and release.yml, before flutter-action.
set -euo pipefail

if command -v unzip >/dev/null 2>&1; then
  echo "unzip is on PATH: $(command -v unzip)"
  exit 0
fi
if ! command -v 7z >/dev/null 2>&1; then
  echo "::error::Neither unzip nor 7z is on PATH, so flutter-action cannot unpack the Flutter SDK."
  exit 1
fi
shim_dir="${RUNNER_TEMP:?RUNNER_TEMP is not set}/unzip-shim"
mkdir -p "$shim_dir"
cp "$(dirname "${BASH_SOURCE[0]}")/unzip_via_7z.sh" "$shim_dir/unzip"
chmod +x "$shim_dir/unzip"
echo "${shim_dir}" >> "${GITHUB_PATH:?GITHUB_PATH is not set}"
echo "unzip is not on PATH; using 7-Zip ($(command -v 7z)) through $shim_dir/unzip"
