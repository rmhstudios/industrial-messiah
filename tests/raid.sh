#!/usr/bin/env bash
# One person with the first sword against raids at three ranks, through the real client. Fails if a plain fighter cannot win.
cd "$(dirname "$0")/.."; O=$(timeout 115 ${GODOT:-godot} --headless --fixed-fps 30 --path . -- --nosave --host x --port 24711 --bot raid 2>&1); R=$?
echo "$O" | grep -vE '^ +(GDScript backtrace|\[)' | grep -vE 'leaked at exit|still in use' | grep -E '^BOT|^  +[0-9]|SCRIPT ERROR|^ERROR|SCRIPT ERROR|at: .*res://|handle_crash'; echo "$O" | grep -qE 'SCRIPT ERROR|handle_crash' && R=1; exit $R
