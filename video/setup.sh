#!/usr/bin/env bash
# One-time setup for the video tooling: a Python venv with the audio/ASR packages.
# System tools needed: flutter, Xvfb, xdotool, ffmpeg, ImageMagick and node with
# Playwright (preinstalled in the cloud image), plus xclip (installed below).
set -euo pipefail
command -v xclip >/dev/null || apt-get install -y -q xclip
V="$(cd "$(dirname "$0")" && pwd)"
python3 -m venv "$V/.venv"
"$V/.venv/bin/pip" install -q --upgrade pip
"$V/.venv/bin/pip" install -q numpy scipy noisereduce faster-whisper python-xlib
echo "venv ready: $V/.venv"
