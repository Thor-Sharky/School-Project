#!/usr/bin/env bash
# Take an in-engine screenshot on a virtual display. Args are passed to tests/screenshot.gd.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
timeout "${SHOT_TIMEOUT:-180}" xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 \
  --resolution 1280x720 -s res://tests/screenshot.gd -- "$@"
