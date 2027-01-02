#!/usr/bin/env bash
# tools/bench.sh [preset 0-4] [WxH] [more flags, e.g. --set-rt 3 --frames 300]. Needs a real graphics card to mean anything.
cd "$(dirname "$0")/.." || exit 1; P=${1:-3}; R=${2:-1920x1080}; shift; shift
${GODOT:-godot} --path . --rendering-method forward_plus --disable-vsync --resolution "$R" -- --shot bench --preset "$P" "$@" 2>&1 | grep -E 'BENCH|SCRIPT ERROR'
