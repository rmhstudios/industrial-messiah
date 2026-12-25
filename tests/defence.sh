#!/usr/bin/env bash
# Raids on a base nobody is at: automatic defence must keep it. `all` prints the whole table (4 minutes).
cd "$(dirname "$0")/.."; timeout 400 ${GODOT:-godot} --headless --path . -s tests/defence.gd -- "$@" 2>&1 | grep -vE '^Godot|^Initialize|^$'; exit ${PIPESTATUS[0]}
