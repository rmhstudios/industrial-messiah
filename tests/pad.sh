#!/usr/bin/env bash
# Plays with a made-up controller, from the main menu to the last window: nothing but button and stick events. Then the same
# menus and windows by the keys alone.
# ONLY=tablets takes just that part of the controller. Some need what those before them built, stations for one. ONLY=keys: the keys.
cd "$(dirname "$0")/.." || exit 1; T=0
play() {
	local D O R; D=$(mktemp -d); O=$(XDG_DATA_HOME="$D" timeout ${LIMIT:-400} "${GODOT:-godot}" --headless --fixed-fps 60 --path . -- --bot "$@" 2>&1); R=$?
	echo "$O" | grep -vE 'leaked at exit|still in use' | grep -E '^BOT|^  +[0-9]|SCRIPT ERROR|^ERROR|at: .*res://|handle_crash|\.gd:[0-9]+'; echo "$O" | grep -qE 'SCRIPT ERROR|handle_crash' && R=1
	[ $R != 0 ] && T=$R || rm -rf "$D"
}
[ "${ONLY:-}" = keys ] || play pad ${ONLY:+--only "$ONLY"}
[ "${ONLY:-keys}" != keys ] || play keys
exit $T
