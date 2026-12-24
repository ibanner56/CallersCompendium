#!/usr/bin/env bash
# Records one intro-video scene from the real app under a virtual display.
#   bin/build_app.sh                      (once, and after changing a scene)
#   bin/run_scene.sh SCENE [STATE]
# STATE names an app-data directory under work/state/ (default: SCENE's own,
# copied fresh from work/state/base when that exists, so every take starts the
# same; BASE=name copies from another one, BASE=none starts empty).
# OPEN_FILE=path starts the app with that file, as if it had been opened from a mail.
# VIDEO_DISPLAY picks the virtual display, so scenes can run side by side.
set -euo pipefail
V="$(cd "$(dirname "$0")/.." && pwd)"
SCENE="$1"; STATE="${2:-$SCENE}"; BASE="${BASE:-base}"
APP="$V/../app/build/linux/x64/profile/bundle/compendium_app"
[ -x "$APP" ] || { echo "no recording app: run bin/build_app.sh"; exit 1; }
export DISPLAY="${VIDEO_DISPLAY:-:99}"
pgrep -f "Xvfb $DISPLAY " >/dev/null || { Xvfb "$DISPLAY" -screen 0 2880x1620x24 -nolisten tcp >/dev/null 2>&1 & sleep 1; }
S="$V/work/state/$STATE"
if [ "$STATE" = "$SCENE" ] && [ "$SCENE" != "$BASE" ]; then
  rm -rf "$S"
  [ ! -d "$V/work/state/$BASE" ] || cp -a "$V/work/state/$BASE" "$S"
fi
mkdir -p "$S/data" "$S/config" "$S/cache" "$V/work/rec"
# Never let a failed run leave the previous take looking current.
rm -f "$V/work/rec/$SCENE.mp4" "$V/work/rec/$SCENE.cues" "$V/work/rec/$SCENE.error"
# Xvfb is left running on purpose, for the next scene.
XDG_DATA_HOME="$S/data" XDG_CONFIG_HOME="$S/config" XDG_CACHE_HOME="$S/cache" GDK_SCALE=2 \
  SCENE="$SCENE" VIDEO_DIR="$V" "$APP" > "$V/work/rec/$SCENE.log" 2>&1 || true
if [ -f "$V/work/rec/$SCENE.error" ]; then echo "FAILED $SCENE: $(head -1 "$V/work/rec/$SCENE.error")"; exit 1
elif [ "$SCENE" != repl ] && ! grep -q " stop " "$V/work/rec/$SCENE.cues" 2>/dev/null; then echo "FAILED $SCENE: no recording (see work/rec/$SCENE.log)"; exit 1
else echo "ok $SCENE"; fi
