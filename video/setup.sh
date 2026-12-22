#!/usr/bin/env bash
# One-time setup for the video tooling: a Python venv with the audio/ASR packages.
# System tools needed (preinstalled in the cloud image): flutter, Xvfb, xdotool, ffmpeg, ImageMagick.
set -euo pipefail
V="$(cd "$(dirname "$0")" && pwd)"
python3 -m venv "$V/.venv"
"$V/.venv/bin/pip" install -q --upgrade pip
"$V/.venv/bin/pip" install -q numpy scipy noisereduce faster-whisper python-xlib
echo "venv ready: $V/.venv"
