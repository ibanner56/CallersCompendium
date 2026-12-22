#!/usr/bin/env bash
# Records one intro-video scene from the real app under a virtual display.
#   bin/run_scene.sh SCENE [STATE]
# STATE names an app-data directory under work/state/ (default: SCENE's own,
# copied from work/state/base when that exists, so every take starts the same).
set -euo pipefail
V="$(cd "$(dirname "$0")/.." && pwd)"
SCENE="$1"; STATE="${2:-$SCENE}"
export DISPLAY="${VIDEO_DISPLAY:-:99}"
pgrep -f "Xvfb $DISPLAY" >/dev/null || { Xvfb "$DISPLAY" -screen 0 2880x1620x24 -nolisten tcp >/dev/null 2>&1 & sleep 1; }
S="$V/work/state/$STATE"
if [ "$STATE" = "$SCENE" ] && [ -d "$V/work/state/base" ] && [ "$SCENE" != base ]; then
  rm -rf "$S"; cp -a "$V/work/state/base" "$S"
fi
mkdir -p "$S/data" "$S/config" "$S/cache" "$V/work/rec"
# Never let a failed run leave the previous take looking current.
rm -f "$V/work/rec/$SCENE.mp4" "$V/work/rec/$SCENE.cues" "$V/work/rec/$SCENE.error"
# Xvfb is left running on purpose, for the next scene.
cd "$V/../app"
XDG_DATA_HOME="$S/data" XDG_CONFIG_HOME="$S/config" XDG_CACHE_HOME="$S/cache" GDK_SCALE=2 \
  flutter drive --profile -d linux --no-pub \
  --driver test_driver/integration_test.dart --target integration_test/scenes_test.dart \
  --dart-define=SCENE="$SCENE" --dart-define=VIDEO_DIR="$V" --dart-define=VIDEO_DISPLAY="$DISPLAY" \
  2>&1 | tee "$V/work/rec/$SCENE.log" | grep -E "^(All tests|Some tests|SCENE FAILED|.*EXCEPTION)" || true
