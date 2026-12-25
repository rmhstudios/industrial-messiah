#!/bin/sh
# The world behind the title: two laps without errors, no save, no crane, and nothing left of it once a game starts.
cd "$(dirname "$0")/.."; L=$(mktemp); timeout "${LIMIT:-110}" godot --headless --path . --fixed-fps 30 -- --bot title > "$L" 2>&1
grep -E "FAIL|BOT|SCRIPT ERROR|at: .*res:" "$L"; grep -q "BOT title OK" "$L" && ! grep -q "SCRIPT ERROR" "$L"; r=$?; rm -f "$L"; exit $r
