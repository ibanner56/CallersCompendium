#!/usr/bin/env bash
# Downloads the approved background music (not committed: media stays out of the repo).
#   "St Louis Waltz", Lucas Gonze (2009), solo parlor guitar.
#   Licence: CC0 1.0 (archive.org item metadata licenseurl
#   http://creativecommons.org/publicdomain/zero/1.0/, uploaded by the performer).
#   Source: https://archive.org/details/StLouisWaltz
set -euo pipefail
cd "$(dirname "$0")"
[ -s st-louis-waltz.mp3 ] || curl -fsSL -o st-louis-waltz.mp3 \
  https://archive.org/download/StLouisWaltz/LucasGonze-StLouisWaltz.mp3
ffprobe -v error -show_entries format=duration -of csv=p=0 st-louis-waltz.mp3
