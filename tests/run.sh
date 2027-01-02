#!/usr/bin/env bash
# Runs every unit test, on all cores. Usage: tests/run.sh [test_name ...]   PART=unit takes only the rules, PART=client only what the player sees.
# HALF=1 or 2 takes every other one of those: for two machines. Only both together are all.
# As many games as there are cores share the tests: each takes the next one nobody has. So the engine starts a few times, not once per test.
# What the player sees runs at 60 pictures of game time a second, as fast as the machine makes them: nobody waits for the wall, and a slow machine sees the same.
cd "$(dirname "$0")/.." || exit 1; G=${GODOT:-godot}; N=${JOBS:-$(nproc)}; D=$(mktemp -d); mkdir "$D/taken" "$D/log"; T0=$SECONDS
go() { local n=$1 step=; shift; [[ $* != *tests/client.gd* ]] || step="--fixed-fps 60"; timeout -k 5 "${LIMIT:-150}" "$G" --headless $step --path . "$@" > "$D/log/$n" 2>&1 || echo "NONZERO $n" >> "$D/log/$n"; }
OWN="keep_test captains_test captain_agag_test captain_nimrod_test captain_tubal_test angels_test serpent_test brood_test trophies_test boons_test scrolls_test plans_test damage_test alerts_test callings_test old_worlds_test leaders_test parley_test opinions_test war_test demands_test feuds_test envoys_test"   # files that run by themselves
for p in $OWN; do declare "$p=tests/$p.gd"; done; unit="tests/unit.gd tests/fights.gd tests/raids.gd tests/diggings.gd tests/works_test.gd tests/forts_test.gd tests/duel_test.gd tests/servants_test.gd tests/visions_test.gd"; client="tests/cockpit_test.gd tests/captains_view_test.gd tests/captain_agag_view_test.gd tests/captain_nimrod_view_test.gd tests/captain_tubal_view_test.gd tests/angels_view_test.gd tests/keep_walls_test.gd tests/armoury_test.gd tests/imbue_test.gd tests/client_test.gd tests/gait_test.gd tests/depths_test.gd tests/fights_client.gd tests/raids_client.gd tests/servants_client.gd tests/diggings_client.gd tests/forts_client.gd tests/scene_test.gd tests/serpent_view_test.gd tests/plans_client.gd tests/alerts_client.gd tests/damage_client.gd tests/scrolls_view_test.gd tests/callings_client.gd tests/visions_client.gd"   # works_test.gd extends raids.gd, which extends fights.gd, which extends unit.gd: it runs all four
PART=${PART:-unit client}; HALF=${HALF:-}; [[ " $PART " != *" unit "* ]] || PART+=" $OWN"
[[ $HALF == "" || $HALF == [12] ]] || { echo "HALF is 1 or 2"; echo "TESTS FAILED"; exit 1; }
OWN+=" prayer_test"; declare "prayer_test=tests/prayer_test.gd"; [[ " $PART " != *" unit "* ]] || PART+=" prayer_test"   # on a line of its own, like those below
every() { local f=; for p in $PART; do f+=" ${!p}"; done; grep -hoE '^func test_[a-z_0-9]+' $f | cut -c6- | sort; }
half() { every | uniq | awk -v h="$1" 'NR % 2 == h % 2'; }
want() { if [ "$HALF" ]; then half "$HALF"; else every; fi; }
client+=" tests/demands_client.gd"
client+=" tests/goods_test.gd"
client+=" tests/hues_test.gd"
client+=" tests/prayer_client.gd"
client+=" tests/lens_test.gd"
client+=" tests/settings_test.gd"
client+=" tests/parley_client.gd"
if [ $# -gt 0 ]; then
	U=(); C=(); for t in "$@"; do mine=; for p in $OWN; do if grep -q "^func $t(" "${!p}"; then mine=$p; echo "$t" >> "$D/$p"; break; fi; done; [ -z "$mine" ] || continue; if grep -qh "^func $t(" $unit; then U+=("$t"); else C+=("$t"); fi; done
	# shellcheck disable=SC2046  # the words are meant to be split
	for p in $OWN; do [ ! -f "$D/$p" ] || go "$p" -s "${!p}" -- $(cat "$D/$p") & done; [ ${#U[@]} = 0 ] || go unit -s tests/visions_test.gd -- "${U[@]}" & [ ${#C[@]} = 0 ] || go client -s tests/client.gd -- "${C[@]}" & wait; W=$(printf '%s\n' "$@" | sort)
else
	[ -z "$HALF" ] || for t in $(half $((3 - HALF))); do mkdir "$D/taken/$t"; done   # the other machine has those
	if [[ $PART == *client* && $HALF != 2 ]]; then for i in line goodbye arms_test; do go $i -s tests/$i.gd & done; fi   # these mostly wait
	# shellcheck disable=SC2206  # the words are meant to be split
	P=($PART); for i in $(seq "$N"); do
		# shellcheck disable=SC2046  # the words are meant to be split
		{ for j in "${!P[@]}"; do p=${P[$(((i + j) % ${#P[@]}))]}; go $p$i -s tests/$([ $p = unit ] && echo visions_test || echo $p).gd -- pool "$D/taken"; done; } &
	done; wait; W=$(want)
fi
for t in $(every | uniq -d); do echo "NONZERO two tests are called $t" >> "$D/log/names"; done
for t in $(comm -23 <(echo "$W") <(grep -hoE '^DONE [a-z_0-9]+' "$D"/log/* | cut -c6- | sort)); do echo "NONZERO $t did not finish" >> "$D/log/names"; done
grep -hE '^DONE|FAIL|NONZERO|SCRIPT ERROR|Parse Error|at: .*res://|  tick|  water' "$D"/log/* | sed 's/^DONE //'
if grep -qE 'FAIL|NONZERO|SCRIPT ERROR|Parse Error' "$D"/log/*; then
	for f in $(grep -lE 'FAIL|NONZERO|SCRIPT ERROR|Parse Error' "$D"/log/*); do echo "== ${f##*/}"; grep -E -B2 -A8 'FAIL|NONZERO|SCRIPT ERROR|Parse Error' "$f" | head -60; done; echo "all logs: $D"; echo "TESTS FAILED"; exit 1
fi; rm -rf "$D"; echo "ALL $(echo "$W" | wc -l) TESTS${HALF:+ OF HALF $HALF} PASSED in $((SECONDS - T0)) s"
