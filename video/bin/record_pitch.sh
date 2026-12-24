#!/usr/bin/env bash
# Records every pitch scene in turn (each from a fresh copy of work/state/base).
set -uo pipefail
V="$(cd "$(dirname "$0")/.." && pwd)"
for s in ${@:-p_collect p_program p_perform p_dialect p_more}; do "$V/bin/run_scene.sh" "$s"; done
