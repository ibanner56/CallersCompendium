#!/usr/bin/env bash
# Builds the recording app once (profile mode, all scenes in it); run_scene.sh
# picks the scene when it starts it. Re-run after changing app/integration_test.
set -euo pipefail
cd "$(dirname "$0")/../../app"
flutter build linux --profile --no-pub --target integration_test/scenes_test.dart
