#!/usr/bin/env bash
# Runs every unit test, on all cores. Usage: tests/run.sh [test_name ...]   PART=unit takes only the rules, PART=client only what the player sees.
# HALF=1 or 2 takes every other one of those: for two machines. Only both together are all.
# As many games as there are cores share the tests: each takes the next one nobody has. So the engine starts a few times, not once per test.
# What the player sees runs at 60 pictures of game time a second, as fast as the machine makes them: nobody waits for the wall, and a slow machine sees the same.
cd "$(dirname "$0")/.." || exit 1; G=${GODOT:-godot}; N=${JOBS:-$(nproc)}; D=$(mktemp -d); mkdir "$D/taken" "$D/log"; T0=$SECONDS
go() { local n=$1 step=; shift; [[ $* != *tests/view.gd* ]] || step="--fixed-fps 60"; timeout -k 5 "${LIMIT:-150}" "$G" --headless $step --path . "$@" > "$D/log/$n" 2>&1 || echo "NONZERO $n" >> "$D/log/$n"; }
# The runners find the files of tests/rules and tests/view by themselves. PART `unit` is the first, `client` the second.
runner() { if [ "$1" = unit ]; then echo tests/rules.gd; else echo tests/view.gd; fi; }
folder() { if [ "$1" = unit ]; then echo tests/rules; else echo tests/view; fi; }
PART=${PART:-unit client}; HALF=${HALF:-}
[[ $HALF == "" || $HALF == [12] ]] || { echo "HALF is 1 or 2"; echo "TESTS FAILED"; exit 1; }
every() { local f=; for p in $PART; do f+=" $(folder $p)/*.gd"; done; grep -hoE '^func test_[a-z_0-9]+' $f | cut -c6- | sort; }
half() { every | uniq | awk -v h="$1" 'NR % 2 == h % 2'; }
want() { if [ "$HALF" ]; then half "$HALF"; else every; fi; }
if [ $# -gt 0 ]; then
	U=(); C=(); for t in "$@"; do if grep -q "^func $t(" tests/rules/*.gd; then U+=("$t"); else C+=("$t"); fi; done
	[ ${#U[@]} = 0 ] || go unit -s tests/rules.gd -- "${U[@]}" & [ ${#C[@]} = 0 ] || go client -s tests/view.gd -- "${C[@]}" & wait; W=$(printf '%s\n' "$@" | sort)
else
	[ -z "$HALF" ] || for t in $(half $((3 - HALF))); do mkdir "$D/taken/$t"; done   # the other machine has those
	if [[ $PART == *client* && $HALF != 2 ]]; then for i in line goodbye arms_test; do go $i -s tests/$i.gd & done; fi   # these mostly wait
	read -ra P <<< "$PART"; for i in $(seq "$N"); do
		{ for j in "${!P[@]}"; do p=${P[$(((i + j) % ${#P[@]}))]}; go $p$i -s "$(runner "$p")" -- pool "$D/taken"; done; } &
	done; wait; W=$(want)
fi
for t in $(every | uniq -d); do echo "NONZERO two tests are called $t" >> "$D/log/names"; done
for t in $(comm -23 <(echo "$W") <(grep -hoE '^DONE [a-z_0-9]+' "$D"/log/* | cut -c6- | sort)); do echo "NONZERO $t did not finish" >> "$D/log/names"; done
grep -hE '^DONE|FAIL|NONZERO|SCRIPT ERROR|Parse Error|at: .*res://|  tick|  water' "$D"/log/* | sed 's/^DONE //'
if grep -qE 'FAIL|NONZERO|SCRIPT ERROR|Parse Error' "$D"/log/*; then
	for f in $(grep -lE 'FAIL|NONZERO|SCRIPT ERROR|Parse Error' "$D"/log/*); do echo "== ${f##*/}"; grep -E -B2 -A8 'FAIL|NONZERO|SCRIPT ERROR|Parse Error' "$f" | head -60; done; echo "all logs: $D"; echo "TESTS FAILED"; exit 1
fi; rm -rf "$D"; echo "ALL $(echo "$W" | wc -l) TESTS${HALF:+ OF HALF $HALF} PASSED in $((SECONDS - T0)) s"
