#!/usr/bin/env bash
# Fast syntax and type check of every script by loading the project once, and whether docs/wiki still fits the game. Prints "scripts ok" when clean.
# check.sh game: without the words on screen and the wiki. check.sh words: only those.
cd "$(dirname "$0")/.."; if [ "${1:-}" = words ]; then R=0; python3 tools/lint_text.py || R=1; tools/wiki.sh check || R=1; exit $R; fi
O=$(${GODOT:-godot} --headless --path . -s tools/check.gd 2>&1); R=$?
echo "$O" | grep -A1 -E 'Parse Error|SCRIPT ERROR|SHADER ERROR|^scripts|failed$' | grep -vE '^--|Could not (parse|resolve)|external class member' | sed 's/^ *at: GDScript::reload/   /' | awk '!s[$0]++'; python3 tools/lint_else.py || R=1; [ "${1:-}" = game ] || { python3 tools/lint_text.py || R=1; tools/wiki.sh check || R=1; }; for f in shaders/*.gdshader; do n=$(basename "$f" .gdshader); [ -f "shaders/ready/$n.tres" ] || { echo "$n is not in shaders/ready: run tools/ready.sh"; R=1; }; done
V=$(sed -n 's/^const VERSION := "\(.*\)".*/\1/p' scripts/data.gd); grep -qxF "config/version=\"$V\"" project.godot || { echo "config/version in project.godot is not $V, and Windows shows it for the exe"; R=1; }; N=$(git ls-files -co --exclude-standard | grep -iE '(^|/)(con|prn|aux|nul|com[0-9]|lpt[0-9])(\.[^/]*)?(/|$)'); [ -z "$N" ] || { echo "Windows takes no file of this name: $N"; R=1; }; exit $R
