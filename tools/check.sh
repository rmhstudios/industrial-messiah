#!/usr/bin/env bash
# Fast syntax and type check of every script by loading the project once, whether docs/wiki still fits the game, and whether every pointer into the docs leads somewhere. Prints "scripts ok" when clean.
# check.sh game: without the words on screen, the wiki and the docs. check.sh words: only those.
cd "$(dirname "$0")/.." || exit 1; if [ "${1:-}" = words ]; then R=0; python3 tools/lint_text.py || R=1; python3 tools/lint_docs.py || R=1; tools/wiki.sh check || R=1; python3 tools/ci/news.py check || R=1; exit $R; fi
O=$(${GODOT:-godot} --headless --path . -s tools/check.gd 2>&1); R=$?
echo "$O" | grep -A1 -E 'Parse Error|SCRIPT ERROR|SHADER ERROR|^scripts|failed$' | grep -vE '^--|Could not (parse|resolve)|external class member' | sed 's/^ *at: GDScript::reload/   /' | awk '!s[$0]++'
# The lints, one on each line, so that two branches can each add theirs.
for l in \
	else \
	layers \
	names \
	note \
	private \
	style \
	tests \
	ties \
	ui \
	wire \
	; do python3 "tools/lint_$l.py" || R=1; done
[ "${1:-}" = game ] || { python3 tools/lint_text.py || R=1; python3 tools/lint_docs.py || R=1; tools/wiki.sh check || R=1; python3 tools/ci/news.py check || R=1; }
for f in shaders/*.gdshader; do n=$(basename "$f" .gdshader); [ -f "shaders/ready/$n.tres" ] || { echo "$n is not in shaders/ready: run tools/ready.sh"; R=1; }; done
! grep -n '^config/version=' project.godot || { echo "The version stands in the file VERSION alone, tools/ci/stamp.sh puts it into project.godot for a build"; R=1; }; N=$(git ls-files -co --exclude-standard | grep -iE '(^|/)(con|prn|aux|nul|com[0-9]|lpt[0-9])(\.[^/]*)?(/|$)'); [ -z "$N" ] || { echo "Windows takes no file of this name: $N"; R=1; }; N=$(git grep -l --untracked 'create_shadow_meshes=true' -- '*.import'); [ -z "$N" ] || { echo "Nothing draws the shadow twins of these models, they only take up memory. Set meshes/create_shadow_meshes=false: $N"; R=1; }
N=$(git grep -l --untracked 'import_script/path=""' -- '*.glb.import'); [ -z "$N" ] || { echo "These models bring materials of their own, which every player's computer compiles and nothing draws. Set import_script/path=\"res://scripts/plain_import.gd\": $N"; R=1; }
exit $R
