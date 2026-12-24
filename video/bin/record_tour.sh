#!/usr/bin/env bash
# Records tour scenes from script/tour_scenes.py, each from a fresh copy of its
# base library:  record_tour.sh [SCENE...]   (default: all)
# JOBS=2 runs two at a time on two displays, for rehearsals only: sharing the
# machine delays each click by up to a second, so real takes are recorded alone.
# The two-device sync scenes always run one after the other. Exits 1 if any scene failed.
set -uo pipefail
V="$(cd "$(dirname "$0")/.." && pwd)"
one() { # DISPLAY SCENE
  local open; open="$(python3 "$V/script/tour_scenes.py" --open "$2")"
  rm -f "$V/work/rec/$2".{mp4,cues,error}
  python3 "$V/script/tour_scenes.py" "$2" > "$V/work/rec/$2.json" || { echo "FAILED $2: no step list"; return 1; }
  [ -z "$open" ] || export OPEN_FILE="$V/$open"; [ -n "$open" ] || unset OPEN_FILE
  SCENE_FILE="$V/work/rec/$2.json" VIDEO_DISPLAY="$1" WIN_SIZE="$(python3 "$V/script/tour_scenes.py" --size "$2")" \
    BASE="$(python3 "$V/script/tour_scenes.py" --base "$2")" "$V/bin/run_scene.sh" "$2"
}
mkdir -p "$V/work/rec"
scenes=("$@"); [ $# -gt 0 ] || mapfile -t scenes < <(python3 "$V/script/tour_scenes.py" --list)
run() { local d="$1" bad=0; shift; for s in "$@"; do one "$d" "$s" || bad=1; done; return $bad; }
case " ${scenes[*]} " in *" l_sync_a "*) case " ${scenes[*]} " in *" l_sync_end "*) ;;
  *) echo "note: l_sync_a leaves a live sync store; run l_sync_end afterwards" ;; esac ;; esac
if [ "${JOBS:-1}" = 1 ]; then run :99 "${scenes[@]}"; exit; fi
a=(); b=(); for i in "${!scenes[@]}"; do if ((i % 2)) && [[ "${scenes[i]}" != l_sync_[abe]* ]]; then b+=("${scenes[i]}"); else a+=("${scenes[i]}"); fi; done
run :99 "${a[@]}" & pa=$!
pb=; [ ${#b[@]} -eq 0 ] || { run :98 "${b[@]}" & pb=$!; }
bad=0; wait $pa || bad=1; [ -z "$pb" ] || wait $pb || bad=1
exit $bad
