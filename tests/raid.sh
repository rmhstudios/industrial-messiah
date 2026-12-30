#!/usr/bin/env bash
# One person alone against raids, through the real client, many at the same time. Whoever only runs up and swings wins the first raid and loses most from rank 5 on.
# Whoever guards, parries and strikes who is open wins four of five. From rank 5 every house is met TRIES/4 times, and whoever guards wins three of five against each
# house over all those ranks. RANKS="5 9" WHO=guard HOUSES="0 1" TRIES=4 take some. JOBS=2 for a machine that has other work.
cd "$(dirname "$0")/.."; D=$(mktemp -d); T=${TRIES:-16}; each=$(((T + 3) / 4))
one() { timeout 600 "${GODOT:-godot}" --headless --fixed-fps 30 --path . -- --nosave --host x --port $((24711 + $5)) --bot raid --who "$1" --rank "$2" --house "$3" --tries "$4" > "$6/$1.$2.$3" 2>&1 || echo "NONZERO $1 $2 $3" >> "$6/$1.$2.$3"; }
export -f one; n=0; for r in ${RANKS:-0 5 8 9 12}; do for q in ${WHO:-swing guard}; do
	if [ "$r" = 0 ]; then echo "$q $r -1 $T $((n++))"; else for h in ${HOUSES:-0 1 2 3}; do echo "$q $r $h $each $((n++))"; done; fi
done; done | xargs -P "${JOBS:-$(nproc)}" -L1 bash -c 'one "$1" "$2" "$3" "$4" "$5" '"$D" _
bad=0; declare -A wins of
for r in ${RANKS:-0 5 8 9 12}; do for q in ${WHO:-swing guard}; do
	won=0; all=0; by=""
	for f in "$D/$q.$r".*; do
		h=${f##*.}; grep -E '^  +[0-9]' "$f" | sed "s/^/$q /"; grep -E 'SCRIPT ERROR|NONZERO|handle_crash|at: .*res://' "$f" && bad=1; read -r _ _ _ w a < <(grep '^RAID' "$f")
		[ "$a" ] || { echo "FAIL $q $r house $h did not finish"; bad=1; continue; }
		won=$((won + w)); all=$((all + a)); [ "$h" = -1 ] && continue; by+=" $w/$a"; wins[$q$h]=$((${wins[$q$h]:-0} + w)); of[$q$h]=$((${of[$q$h]:-0} + a))
	done
	if [ "$r" = 0 ] || [ "$q" = guard ]; then good=$((won * 5 >= all * 4)); else good=$((won * 2 < all)); fi
	line="$q, rank $r: $won of $all${by:+  (Hiddekel Gihon Pison Euphrates:$by)}"; [ $good = 1 ] && [ $all -gt 0 ] && echo "ok   $line" || { echo "FAIL $line"; bad=1; }
done; done
for h in ${HOUSES:-0 1 2 3}; do
	[ "${of[guard$h]}" ] || continue; line="guard against house $h: ${wins[guard$h]} of ${of[guard$h]}"; [ $((wins[guard$h] * 5)) -ge $((of[guard$h] * 3)) ] && echo "ok   $line" || { echo "FAIL $line"; bad=1; }
done; rm -r "$D"; exit $bad
