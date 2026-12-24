#!/usr/bin/env bash
# Fast syntax and type check of every script by loading the project once. Prints "scripts ok" when clean.
cd "$(dirname "$0")/.."; O=$(${GODOT:-godot} --headless --path . -s tools/check.gd 2>&1); R=$?
echo "$O" | grep -A1 -E 'Parse Error|SCRIPT ERROR|SHADER ERROR|^scripts|failed$' | grep -vE '^--|Could not (parse|resolve)|external class member' | sed 's/^ *at: GDScript::reload/   /' | awk '!s[$0]++'; python3 tools/lint_else.py || R=1; python3 tools/lint_text.py || R=1; exit $R
