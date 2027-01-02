#!/usr/bin/env bash
# export.sh PRESET FILE : builds the game (Windows, Linux or macOS). Needs a screen and a graphics driver, `xvfb-run -a tools/export.sh ...`
# with a software one will do. Always through this script: what an earlier export left in .godot/exported makes the next one leave out our shaders.
# ERRORS=1: with the debug template of the engine. Only that one writes down an error in a script, with where it was, and has a crash handler. It costs one picture in seven,
# so the early builds from main have it, and numbered versions do not.
set -uo pipefail; cd "$(dirname "$0")/.." || exit 1; mkdir -p "$(dirname "$2")"; rm -rf .godot/exported
"${GODOT:-godot}" --path . --rendering-method forward_plus --audio-driver Dummy "--export-$([ "${ERRORS:-}" ] && echo debug || echo release)" "$1" "$2" 2>&1 | tee export.txt | grep --line-buffered -vE '^\[ *[0-9]+% \]'; R=${PIPESTATUS[0]}
[ "$R" = 0 ] || echo "Godot ended with exit code $R$([ "$R" -le 128 ] || echo ", signal $(kill -l $((R-128)))"), after $(wc -l < export.txt | tr -d ' ') lines"
# How many MB a build may have, a tenth more than it had on 2027-01-02. Every player loads and keeps them, so this is raised on purpose, in the pull request that needs it and with the reason in there.
fits() {
	local most mb d; case $1 in Windows) most=450;; Linux) most=420;; macOS) most=460;; *) return 0;; esac
	d=$(dirname "$2")
	# shellcheck disable=SC2046  # the words are meant to be split
	mb=$(($(cat "$2" $([[ $2 = *.zip ]] || ls "${2%.*}.pck" "$d"/*messiah_native.*) | wc -c) / 1000000))
	echo "$1: $mb MB, $most at most"; [ $mb -le $most ] || { echo "This build is too big, see fits in tools/export.sh"; return 1; }
}
grep -qE 'baking_shaders|MAC SHADERS' export.txt || { echo "Shaders were not compiled into this build"; exit 1; }
[ -s "$2" ] && python3 -I tools/ci/pck.py has "$2" && fits "$1" "$2" && { [ "${2%.exe}" = "$2" ] || python3 -I tools/ci/pck.py icon "$2"; }
