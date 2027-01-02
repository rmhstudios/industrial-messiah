#!/usr/bin/env bash
# Imports the project. On a fresh checkout the first pass registers the native classes, and the second one uses them. Where .godot comes from an earlier import, which wrote
# them into extension_list.cfg, one is enough.
# Godot's importer sometimes locks up in its own threads and then waits for ever, so each pass has a time limit and is tried again.
cd "$(dirname "$0")/../.." || exit 1; G=${GODOT:-godot}
command -v timeout > /dev/null || timeout() { shift 2; perl -e 'alarm shift; exec @ARGV' "$@"; }   # a Mac has none
pass() {
	for i in 1 2 3 4; do
		timeout -k 5 "${LIMIT:-90}" "$G" --headless --path . --import > import.txt 2>&1; R=$?
		[ $R = 124 ] || [ $R = 137 ] || [ $R = 142 ] || return $R
		echo "Import stood still, try $i:"; tail -n 1 import.txt
	done; return 1
}
K=; grep -q messiah.gdextension .godot/extension_list.cfg 2> /dev/null && K=1
if pass; then [ -z "$K" ] || exit 0; else echo "First pass ended with $?, as expected without native classes"; fi
pass || { grep -vE '^\[ *[0-9]+% \]' import.txt; exit 1; }
