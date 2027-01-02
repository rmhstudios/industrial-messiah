#!/usr/bin/env bash
# One person alone against raids, through the real client, many at the same time. Whoever only runs up and swings wins the first raid and loses most from rank 5 on.
# Whoever guards, parries and strikes who is open wins four of five over all ranks, and most at every rank and against every house. Every fight goes the same way until the game is changed.
# Without anything: 56 fights at four ranks, judged mostly together, since eight at one rank say little. `all`: 160 at five ranks, judged strictly rank by rank. Run that after a change to
# raids, raiders or blades. RANKS="5 9" WHO=guard HOUSES="0 1" TRIES=4 take some, JOBS=2 is for a machine that has other work.
cd "$(dirname "$0")/.." || exit 1; D=$(mktemp -d); trap '[ $? != 0 ] || rm -rf "$D"' EXIT; export D; ALL=; [ "$1" != all ] || ALL=1; RANKS=${RANKS:-0 5${ALL:+ 8} 9 12}; WHO=${WHO:-swing guard}
tries() { if [ "$TRIES" ]; then echo "$TRIES"; elif [ "$ALL" ]; then echo 16; elif [ "$2" = 0 ]; then echo 4; else echo 8; fi; }   # by one process, against one house after the other
one() { timeout 900 "${GODOT:-godot}" --headless --fixed-fps 30 --path . -- --nosave --host x --port $((24711 + $5)) --bot raid --who "$1" --rank "$2" --house "$3" --tries "$4" > "$D/$1.$2.$3" 2>&1 || echo "NONZERO $1 $2 $3" >> "$D/$1.$2.$3"; }
export -f one; n=0; for q in $(printf '%s\n' $WHO | sort); do for r in $RANKS; do for h in ${HOUSES:--1}; do echo "$q $r $h $(tries "$q" "$r") $((n++))"; done; done; done | xargs -P "${JOBS:-$(nproc)}" -L1 bash -c 'one "$@"' _
bad=0; declare -A won of house met
judge() { if [ "$1" = 1 ]; then echo "ok   $2"; else echo "FAIL $2"; bad=1; fi; }
for r in $RANKS; do for q in $WHO; do
	w=0; a=0
	for f in "$D/$q.$r".*; do
		grep -E 'SCRIPT ERROR|NONZERO|handle_crash|at: .*res://' "$f" && bad=1; grep -E '^  +[0-9]' "$f" | sed "s/^/$q /"; read -r _ _ _ x y < <(grep '^RAID' "$f")
		[ "$y" ] || { echo "FAIL $q, rank $r did not finish"; bad=1; continue; }
		w=$((w + x)); a=$((a + y)); [ "$q$r" != "${q}0" ] && [ "$q" = guard ] || continue
		while read -r h how; do met[$h]=$((${met[$h]:-0} + 1)); [ "$how" != won ] || house[$h]=$((${house[$h]:-0} + 1)); done < <(sed -nE 's/.* of house ([0-9]), ([a-z]+).*/\1 \2/p' "$f")
	done
	if [ "$r" = 0 ]; then judge $((a > 0 && w * 5 >= a * 4)) "$q, first raid: $w of $a"; continue; fi
	won[$q]=$((${won[$q]:-0} + w)); of[$q]=$((${of[$q]:-0} + a))
	if [ "$q" = guard ]; then [ "$ALL" ] && g=$((a > 0 && w * 3 >= a * 2)) || g=$((a > 0 && w * 2 > a)); else [ "$ALL" ] && g=$((a > 0 && w * 2 < a)) || g=$((a > 0 && w * 2 <= a)); fi; judge $g "$q, rank $r: $w of $a"
done; done
[ -z "${of[guard]}" ] || judge $((won[guard] * 5 >= of[guard] * 4)) "guard, from rank 5 on: ${won[guard]} of ${of[guard]}"
[ -z "${of[swing]}" ] || judge $((won[swing] * 5 < of[swing] * 2)) "swing, from rank 5 on: ${won[swing]} of ${of[swing]}"
names=(Hiddekel Gihon Pison Euphrates); for h in $(printf '%s\n' "${!met[@]}" | sort); do
	if [ "$ALL" ]; then g=$((${house[$h]:-0} * 5 >= met[$h] * 3)); else g=$((${house[$h]:-0} * 2 >= met[$h])); fi; judge $g "guard against ${names[$h]}: ${house[$h]:-0} of ${met[$h]}"
done; [ $bad = 0 ] && echo "RAID OK" || echo "RAID FAILED"; exit $bad
