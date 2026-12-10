#!/usr/bin/env bash
# Stands in for `unzip` on a Windows runner image that has none, by calling
# 7-Zip, which the image does have. It accepts only the one call
# subosito/flutter-action's setup.sh makes, `unzip -q -o <archive> -d <dir>`,
# and refuses anything else rather than guess what it meant.
# tools/ci/provide_unzip.sh puts it on PATH; test_unzip_via_7z.py tests it.
set -euo pipefail

archive=""
dest="."
while [ "$#" -gt 0 ]; do
  case "$1" in
    -q | -o) shift ;;  # 7-Zip is told below to be quiet and to overwrite
    -d)
      [ "$#" -ge 2 ] || { echo "unzip (7-Zip shim): -d needs a directory" >&2; exit 2; }
      dest="$2"
      shift 2
      ;;
    -*) echo "unzip (7-Zip shim): unsupported option $1" >&2; exit 2 ;;
    *)
      if [ -n "$archive" ]; then
        echo "unzip (7-Zip shim): only one archive, and no member list, is supported" >&2
        exit 2
      fi
      archive="$1"
      shift
      ;;
  esac
done
[ -n "$archive" ] || { echo "unzip (7-Zip shim): no archive given" >&2; exit 2; }

# 7z.exe is a Windows program: give it Windows paths, not Git Bash's.
if command -v cygpath >/dev/null 2>&1; then
  archive=$(cygpath -w "$archive")
  dest=$(cygpath -w "$dest")
fi
exec 7z x -y -bd -bso0 -bsp0 "-o$dest" -- "$archive"
