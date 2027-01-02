#!/usr/bin/env bash
# tools/wiki.sh [check]   Writes the tables in docs/wiki out of scripts/data.gd, then looks for dead links, lost pages and rules no page tells of. check: writes nothing.
cd "$(dirname "$0")/.." || exit 1; R=0; O=$(${GODOT:-godot} --headless --path . -s tools/wiki.gd -- "$@" 2>&1) || R=1; grep -E '^docs/wiki|^wrote|^wiki|ERROR|res://' <<< "$O"; python3 tools/lint_wiki.py || R=1; exit $R
