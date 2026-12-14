#!/usr/bin/env bash
# Re-import assets (refreshes the class cache) and run the headless test suites.
# Usage: tools/run_tests.sh [suite_name ...]
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --fixed-fps 60 -s res://tests/test_runner.gd -- "$@"
