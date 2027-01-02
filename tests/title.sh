#!/bin/sh
# The menu: a painting without a world, your likeness on its own stage, a newer version of the game, and into a game and back without losing anything.
cd "$(dirname "$0")/.." || exit 1; L=$(mktemp); P=${PORT:-24760}; timeout 240 "${GODOT:-godot}" --headless --path . -- --nosave --host x --port "$P" > /dev/null 2>&1 & H=$!
timeout "${LIMIT:-230}" "${GODOT:-godot}" --headless --path . --fixed-fps 30 -- --bot title --update coming --crew "$P" > "$L" 2>&1
grep -E "FAIL|BOT|SCRIPT ERROR|at: .*res:" "$L"; grep -q "BOT title OK" "$L" && ! grep -q "SCRIPT ERROR" "$L"; r=$?; kill $H; rm -f "$L"; exit $r
