#!/usr/bin/env bash
# Run a build command, and run it again only when it failed while fetching a
# prebuilt binary from the network.
#
#   bash tools/ci/retry_transient.sh <command> [args...]
#
# Why: Dart and Flutter commands in CI download native binaries while they
# run, from hosts that fail now and then: the platform builds in ci.yml and
# release.yml, and every `dart run`, `dart test` and `flutter test` in
# _checks.yml, which run the sqlite3 build hook. Each failure below failed a CI
# build between 2026-10-30 and 2026-12-01 with an error that names the download
# rather than the code:
#
#   - the sqlite3 package's build hook downloads a prebuilt libsqlite3 from
#     GitHub releases. It does not check the HTTP status, so an error page
#     arrives as "Hash of downloaded file ... expected ...". On Linux, Flutter
#     printed only "Building assets for package:sqlite3 failed".
#   - packaging/pdfium/pdfium.cmake downloads the pinned pdfium archive
#     ("pdfium: download of ... failed (22: HTTP response code said error)",
#     "(6: Couldn't resolve host name)").
#   - Gradle installs the Android NDK through sdkmanager ("An error occurred
#     while preparing SDK package ...: Error on ZipFile unknown archive"), and
#     resolves the Kotlin Gradle plugin ("could not resolve plugin artifact").
#
# Those messages, two not yet seen (the sqlite3 hook's connection-failure text
# and Gradle's wording for an HTTP failure), and nothing else cause a retry, and
# only when they are among the last 80 lines of output (tail_lines): the failures
# above all ended the build within 31 lines, while an earlier warning the build
# recovered from must not get a later compile error retried. Anything else -- a
# compile error, a failed test, a pdfium pin mismatch -- exits at once with the
# command's own status.
#
# Two patterns are broader than a download, knowingly, and cost at most two
# extra attempts before the real failure is reported unchanged:
#   - "Building assets for package:sqlite3 failed" is any failure of that hook.
#     It is the only text Flutter printed for the Linux download failure, and
#     with the default (prebuilt) source the hook does little else.
#   - a sqlite3 hash mismatch is also what a wrong or tampered asset looks like.
#     A retry never accepts different bytes: every attempt checks the same
#     pinned hash, so a persistent mismatch still fails the build.
#
# Each retry writes a ::warning:: annotation naming the line that matched, so
# a flaky host stays visible on the run summary instead of passing silently.
#
# Environment:
#   RETRY_TRANSIENT_ATTEMPTS       total attempts, default 3
#   RETRY_TRANSIENT_DELAY_SECONDS  wait before retry n is n times this, default 30
#
# Tests: tools/ci/test_retry_transient.py.

set -uo pipefail

if [ "$#" -eq 0 ]; then
  echo "usage: retry_transient.sh <command> [args...]" >&2
  exit 2
fi

attempts="${RETRY_TRANSIENT_ATTEMPTS:-3}"
delay="${RETRY_TRANSIENT_DELAY_SECONDS:-30}"
case "$attempts$delay" in
  *[!0-9]*)
    echo "retry_transient.sh: RETRY_TRANSIENT_ATTEMPTS and RETRY_TRANSIENT_DELAY_SECONDS must be whole numbers" >&2
    exit 2
    ;;
esac
if [ "$attempts" -lt 1 ]; then
  echo "retry_transient.sh: RETRY_TRANSIENT_ATTEMPTS must be at least 1" >&2
  exit 2
fi

# Extended regular expressions, one per line. Keep each one specific to a
# download: a broad pattern would retry real failures. Match within one line:
# CMake wraps its messages, so "pdfium: download of" is the whole first line of
# pdfium.cmake's download-failure message (and appears in no other message).
transient_patterns='Hash of downloaded file [^ ]+ is [0-9a-f]{64}, expected [0-9a-f]{64}
By default, this package downloads a pre-compiled SQLite library
Building assets for package:sqlite3 failed
pdfium: download of
An error occurred while preparing SDK package
could not resolve plugin artifact
Could not (GET|HEAD) '"'"'https?://'

tail_lines=80

log="$(mktemp)"
trap 'rm -f "$log"' EXIT

attempt=1
while :; do
  "$@" 2>&1 | tee "$log"
  status="${PIPESTATUS[0]}"
  if [ "$status" -eq 0 ]; then
    exit 0
  fi

  # -a: a stray NUL byte in the output must not turn the log into "binary".
  matched="$(tail -n "$tail_lines" "$log" | grep -a -m1 -E -e "$transient_patterns" || true)"
  if [ -z "$matched" ]; then
    exit "$status"
  fi
  # Annotations are one line; drop any carriage return a Windows tool printed.
  matched="$(printf '%s' "$matched" | tr -d '\r' | cut -c1-300)"
  if [ "$attempt" -ge "$attempts" ]; then
    echo "::error::Build failed $attempt times, last with a known fetch-failure message; not retrying again (tools/ci/retry_transient.sh): $matched"
    exit "$status"
  fi

  wait_seconds=$((attempt * delay))
  echo "::warning::Build failed with a known fetch-failure message on attempt $attempt of $attempts; retrying in ${wait_seconds}s (tools/ci/retry_transient.sh): $matched"
  sleep "$wait_seconds"
  attempt=$((attempt + 1))
done
