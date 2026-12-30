#!/usr/bin/env bash
# One person alone against raids, through the real client, many at the same time. Whoever only runs up and swings wins the first raid and loses most from rank 5 on.
# Whoever guards, parries and strikes who is open wins four of five. RANKS="5 9" WHO=guard TRIES=3 take some. JOBS=2 for a machine that has other work.
cd "$(dirname "$0")/.."; D=$(mktemp -d); T=${TRIES:-5}
one() { timeout 300 "${GODOT:-godot}" --headless --fixed-fps 30 --path . -- --nosave --host x --port $((24711 + $3)) --bot raid --who "$1" --rank "$2" --tries "$4" > "$5/$1.$2" 2>&1 || echo "NONZERO $1 $2" >> "$5/$1.$2"; }
export -f one; n=0; for r in ${RANKS:-0 5 8 9 12}; do for q in ${WHO:-swing guard}; do echo "$q $r $((n++))"; done; done | xargs -P "${JOBS:-$(nproc)}" -L1 bash -c 'one "$1" "$2" "$3" '"$T $D" _
bad=0; for r in ${RANKS:-0 5 8 9 12}; do for q in ${WHO:-swing guard}; do
	f=$D/$q.$r; grep -E '^  +[0-9]' "$f" | sed "s/^/$q /"; grep -E 'SCRIPT ERROR|NONZERO|handle_crash|at: .*res://' "$f" && bad=1; read -r _ _ _ won all < <(grep '^RAID' "$f"); [ "$all" ] || { echo "FAIL $q $r did not finish"; bad=1; continue; }
	if [ "$r" = 0 ] || [ "$q" = guard ]; then good=$((won * 5 >= all * 4)); else good=$((won * 2 < all)); fi
	[ $good = 1 ] && echo "ok   $q, rank $r: $won of $all" || { echo "FAIL $q, rank $r: $won of $all"; bad=1; }
done; done; rm -r "$D"; exit $bad
