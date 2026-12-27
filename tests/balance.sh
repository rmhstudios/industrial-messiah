#!/usr/bin/env bash
# Balance gate: solo and groups of 2, 4 and 8 must land between 30 and 75 hours. Each once plain and once
# with fruit, where somebody eats at every rank, in the order of gifts that came out shortest (docs/BALANCE.md). Extra args go to the simulator.
# Without any it also plays both ways of living with the land, plain and with
# fruit, in the order that is shortest for that way. For no crew may one take over 12 % longer than the other.
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; D=$(mktemp -d); trap 'rm -rf "$D"' EXIT; F=0; P=()
C=("0" "1 players=2" "1 players=4" "1 players=8" "0 fruit=1" "1 players=2 fruit=8" "1 players=4 fruit=11" "1 players=8 fruit=35")
CREWS=("0" "1 players=2" "1 players=4" "1 players=8")
[ $# -gt 0 ] || { for c in "${CREWS[@]}"; do C+=("$c land=dress" "$c land=subdue"); done
	C+=("0 fruit=2 land=dress" "0 fruit=8 land=subdue" "1 players=2 fruit=2 land=dress" "1 players=2 fruit=2 land=subdue" "1 players=4 fruit=13 land=dress" "1 players=4 fruit=10 land=subdue" "1 players=8 fruit=22 land=dress" "1 players=8 fruit=48 land=subdue"); }
for c in "${C[@]}"; do   # as many at a time as there are cores
	while [ "$(jobs -pr | wc -l)" -ge "${JOBS:-$(nproc)}" ]; do sleep 0.1; done
	timeout 100 "$G" --headless --path . -s tests/balance_sim.gd -- $c "$@" >"$D/${c//[ =]/}" 2>&1 & P+=($!)
done
for p in "${P[@]}"; do wait "$p" || F=1; done; cat "$D"/* | grep -vE '^Godot|^$'
hours() { sed -nE 's/.*: ([0-9.]+) h, earned.*/\1/p' "$D/$1"; }
[ $# -gt 0 ] || for c in "${CREWS[@]}"; do
	n=${c//[ =]/}; awk -v a="$(hours "${n}landdress")" -v b="$(hours "${n}landsubdue")" -v c="$c" 'BEGIN { m = a < b ? a : b; d = a > 0 && b > 0 ? (a > b ? a - b : b - a) / m * 100 : 999; f = (d > 12); printf "land, %s: dressed %s h, subdued %s h, %.0f %% apart%s\n", c, a, b, d, (f ? "  FAIL" : ""); exit f }' || F=1
done
exit $F
