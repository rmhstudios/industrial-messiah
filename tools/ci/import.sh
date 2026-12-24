#!/usr/bin/env bash
# Imports the project on a fresh checkout. The first pass registers the native classes, the second one uses them.
# Godot's importer sometimes locks up in its own threads and then waits for ever, so each pass has a time limit and is tried again.
cd "$(dirname "$0")/../.."; G=${GODOT:-godot}
command -v timeout > /dev/null || timeout() { shift 2; perl -e 'alarm shift; exec @ARGV' "$@"; }   # a Mac has none
pass() {
	for i in 1 2 3 4; do
		timeout -k 5 "${LIMIT:-90}" "$G" --headless --path . --import > import.txt 2>&1; R=$?
		[ $R = 124 ] || [ $R = 137 ] || [ $R = 142 ] || return $R
		echo "Import stood still, try $i:"; tail -n 1 import.txt
	done; return 1
}
pass || echo "First pass ended with $?, as expected without native classes"
pass || { grep -vE '^\[ *[0-9]+% \]' import.txt; exit 1; }
