#!/usr/bin/env bash
# Balance gate: solo and groups of 2, 4 and 8 must land between 30 and 75 hours. Each once plain and once
# with fruit, where somebody eats at every rank, in the order of gifts that came out shortest (docs/BALANCE.md). Extra args go to the simulator.
# Without any it also plays both ways of living with the land, plain and with fruit, in the order that is shortest for that way, and for eight people
# the mixed way. For no crew may dress or subdue take over 12 % longer than the other.
# all: every order of fruit for every crew and way, some 5 minutes on 4 cores. Prints the shortest of each, to be written into the lists below.
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; D=$(mktemp -d); trap 'rm -rf "$D"' EXIT; F=0; P=()
CREWS=("0" "1 players=2" "1 players=4" "1 players=8"); ALL=; [ "${1:-}" = all ] && { ALL=1; shift; }
C=("0" "1 players=2" "1 players=4" "1 players=8" "0 fruit=1" "1 players=2 fruit=8" "1 players=4 fruit=11" "1 players=8 fruit=35")
[ $# -gt 0 ] || { for c in "${CREWS[@]}"; do C+=("$c land=dress" "$c land=subdue"); done
	C+=("0 fruit=8 land=dress" "0 fruit=8 land=subdue" "1 players=2 fruit=6 land=dress" "1 players=2 fruit=2 land=subdue" "1 players=4 fruit=13 land=dress" "1 players=4 fruit=10 land=subdue" "1 players=8 fruit=55 land=dress" "1 players=8 fruit=48 land=subdue"
		"1 players=8 land=mixed" "1 players=8 fruit=34 land=mixed"); }
ORDERS=(8 8 24 64); WAYS=("" " land=dress" " land=subdue" " land=mixed")   # the more people, the closer to the limit
[ -z "$ALL" ] || { C=(); for i in "${!CREWS[@]}"; do for w in "${WAYS[@]}"; do for ((o = 1; o <= ORDERS[i]; o++)); do C+=("${CREWS[i]} fruit=$o$w"); done; done; done; }
for c in "${C[@]}"; do   # as many at a time as there are cores
	while [ "$(jobs -pr | wc -l)" -ge "${JOBS:-$(nproc)}" ]; do sleep 0.1; done
	timeout 100 "$G" --headless --path . -s tests/balance_sim.gd -- $c "$@" >"$D/${c//[ =]/}" 2>&1 & P+=($!)
done
minutes() { sed -nE 's/.*BALANCE [A-Z]+, ([0-9]+) min.*/\1/p' "$D/${1//[ =]/}"; }
for p in "${P[@]}"; do wait "$p" || F=1; done
if [ -n "$ALL" ]; then
	for i in "${!CREWS[@]}"; do for w in "${WAYS[@]}"; do for ((o = 1; o <= ORDERS[i]; o++)); do c="${CREWS[i]} fruit=$o$w"; m=$(minutes "$c"); echo "${m:-0} $c"; done | sort -sn | awk 'NR==1 { m = $1; $1 = ""; printf "%5.1f h, %d min:%s%s\n", m / 60, m, $0, (m < 1800 ? "  FAIL" : "") }'; done; done
	grep -l "BALANCE FAIL" "$D"/* | sed -E 's/.*\//  FAIL: /'; [ $F = 0 ] && echo "ALL ${#C[@]} OK" || echo "NOT ALL OK"; exit $F
fi
cat "$D"/* | grep -vE '^Godot|^$'
hours() { sed -nE 's/.*: ([0-9.]+) h, earned.*/\1/p' "$D/$1"; }
[ $# -gt 0 ] || for c in "${CREWS[@]}"; do
	n=${c//[ =]/}; awk -v a="$(hours "${n}landdress")" -v b="$(hours "${n}landsubdue")" -v c="$c" 'BEGIN { m = a < b ? a : b; d = a > 0 && b > 0 ? (a > b ? a - b : b - a) / m * 100 : 999; f = (d > 12); printf "land, %s: dressed %s h, subdued %s h, %.0f %% apart%s\n", c, a, b, d, (f ? "  FAIL" : ""); exit f }' || F=1
done
exit $F
