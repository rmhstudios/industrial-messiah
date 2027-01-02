#!/usr/bin/env bash
# Plays with a made-up controller, from the main menu to the last window: nothing but button and stick events.
# ONLY=tablets takes just that part. Some need what those before them built, stations for one.
cd "$(dirname "$0")/.." || exit 1; D=$(mktemp -d); trap '[ $? != 0 ] || rm -rf "$D"' EXIT; export XDG_DATA_HOME="$D"; O=$(timeout ${LIMIT:-400} "${GODOT:-godot}" --headless --fixed-fps 60 --path . -- --bot pad ${ONLY:+--only "$ONLY"} 2>&1); R=$?
echo "$O" | grep -vE 'leaked at exit|still in use' | grep -E '^BOT|^  +[0-9]|SCRIPT ERROR|^ERROR|at: .*res://|handle_crash|\.gd:[0-9]+'; echo "$O" | grep -qE 'SCRIPT ERROR|handle_crash' && R=1; exit $R
