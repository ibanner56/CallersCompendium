#!/usr/bin/env bash
# Records tour scenes from script/tour_scenes.py, each from a fresh copy of its
# base library:  record_tour.sh [SCENE...]   (default: all)
# JOBS=2 runs two at a time on two displays, for rehearsals only: sharing the
# machine delays each click by up to a second, so real takes are recorded alone.
set -uo pipefail
V="$(cd "$(dirname "$0")/.." && pwd)"
one() { # DISPLAY SCENE
  local open; open="$(python3 "$V/script/tour_scenes.py" --open "$2")"
  rm -f "$V/work/rec/$2".{mp4,cues,error}
  python3 "$V/script/tour_scenes.py" "$2" > "$V/work/rec/$2.json" || { echo "FAILED $2: no step list"; return; }
  [ -z "$open" ] || export OPEN_FILE="$V/$open"; [ -n "$open" ] || unset OPEN_FILE
  SCENE_FILE="$V/work/rec/$2.json" VIDEO_DISPLAY="$1" WIN_SIZE="$(python3 "$V/script/tour_scenes.py" --size "$2")" \
    BASE="$(python3 "$V/script/tour_scenes.py" --base "$2")" "$V/bin/run_scene.sh" "$2"
}
mkdir -p "$V/work/rec"
scenes=("$@"); [ $# -gt 0 ] || mapfile -t scenes < <(python3 "$V/script/tour_scenes.py" --list)
run() { local d="$1"; shift; for s in "$@"; do one "$d" "$s"; done; }
if [ "${JOBS:-1}" = 1 ]; then run :99 "${scenes[@]}"; exit; fi
a=(); b=(); for i in "${!scenes[@]}"; do if ((i % 2)); then b+=("${scenes[i]}"); else a+=("${scenes[i]}"); fi; done
run :99 "${a[@]}" & [ ${#b[@]} -eq 0 ] || run :98 "${b[@]}" &
wait
