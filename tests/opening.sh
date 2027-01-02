#!/usr/bin/env bash
# Plays the opening through the real client at fixed step, faster than real time. Optional seed.
cd "$(dirname "$0")/.." || exit 1; O=$(timeout ${LIMIT:-400} ${GODOT:-godot} --headless --fixed-fps 30 --path . -- --bot opening --seed "${1:-5}" 2>&1); R=$?
echo "$O" | grep -vE '^ +(GDScript backtrace|\[)' | grep -vE 'leaked at exit|still in use' | grep -E '^BOT|^  +[0-9]|SCRIPT ERROR|^ERROR|SCRIPT ERROR|at: .*res://|handle_crash'; echo "$O" | grep -qE 'SCRIPT ERROR|handle_crash' && R=1; exit $R
