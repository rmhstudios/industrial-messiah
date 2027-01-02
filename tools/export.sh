#!/usr/bin/env bash
# export.sh PRESET FILE : builds the game (Windows, Linux or macOS). Needs a screen and a graphics driver, `xvfb-run -a tools/export.sh ...`
# with a software one will do. Always through this script: what an earlier export left in .godot/exported makes the next one leave out our shaders.
# ERRORS=1: with the debug template of the engine. Only that one writes down an error in a script, with where it was, and has a crash handler. It costs one picture in seven,
# so the early builds from main have it, and numbered versions do not.
set -uo pipefail; cd "$(dirname "$0")/.."; mkdir -p "$(dirname "$2")"; rm -rf .godot/exported
"${GODOT:-godot}" --path . --rendering-method forward_plus --audio-driver Dummy --export-$([ "${ERRORS:-}" ] && echo debug || echo release) "$1" "$2" 2>&1 | tee export.txt | grep --line-buffered -vE '^\[ *[0-9]+% \]'; R=${PIPESTATUS[0]}
[ "$R" = 0 ] || echo "Godot ended with exit code $R$([ "$R" -le 128 ] || echo ", signal $(kill -l $((R-128)))"), after $(wc -l < export.txt | tr -d ' ') lines"
grep -qE 'baking_shaders|MAC SHADERS' export.txt || { echo "Shaders were not compiled into this build"; exit 1; }
[ -s "$2" ] && python3 -I tools/ci/pck.py has "$2" && { [ "${2%.exe}" = "$2" ] || python3 -I tools/ci/pck.py icon "$2"; }
