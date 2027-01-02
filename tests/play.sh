#!/usr/bin/env bash
# A bot plays the guide like a new player, with nothing given to it, and prints how long every step takes. Optional seed, and
# a folder for saves at the start of each step (tools/step.sh draws them).
cd "$(dirname "$0")/.." || exit 1; O=$(timeout ${LIMIT:-170} ${GODOT:-godot} --headless --fixed-fps ${FPS:-20} --path . -- --bot play --seed "${1:-5}" ${2:+--out $2} 2>&1); R=$?
echo "$O" | grep -vE 'leaked at exit|still in use' | grep -E '^BOT|^  +[0-9]|SCRIPT ERROR|^ERROR|at: .*res://|handle_crash'; echo "$O" | grep -qE 'SCRIPT ERROR|handle_crash' && R=1; exit $R
