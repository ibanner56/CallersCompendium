#!/usr/bin/env bash
# Records every pitch scene in turn (each from a fresh copy of work/state/base).
set -uo pipefail
V="$(cd "$(dirname "$0")/.." && pwd)"
for s in ${@:-p_collect p_program p_perform p_dialect p_more}; do
  echo "== $s"; "$V/bin/run_scene.sh" "$s"
  if [ -f "$V/work/rec/$s.error" ]; then echo "FAILED $s: $(head -1 "$V/work/rec/$s.error")"
  elif ! grep -q " stop " "$V/work/rec/$s.cues" 2>/dev/null; then echo "FAILED $s: no recording (see work/rec/$s.log)"
  else echo "ok $s"; fi
done
