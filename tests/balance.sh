#!/usr/bin/env bash
# Balance gate: solo and groups of 2, 4 and 8 must land between 30 and 75 hours. Each plain and with fruit, where somebody eats at every
# rank, in the order of gifts that came out shortest (docs/BALANCE.md), and all of it once more with a rest every seventh day. Extra args go to
# the simulator. Without any it also plays both ways of living with the land, and for eight people the mixed way. For no crew may dress or
# subdue take over 12 % longer than the other.
# all: every order of fruit for every crew and way, with and without the rest, some 20 minutes on 4 cores. Prints the shortest of each, to be
# written into the lists below.
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; D=$(mktemp -d); trap 'rm -rf "$D"' EXIT; F=0
CREWS=("0" "1 players=2" "1 players=4" "1 players=8"); RESTS=("" " sabbath=1"); ALL=; [ "${1:-}" = all ] && { ALL=1; shift; }
C=("0" "1 players=2" "1 players=4" "1 players=8" "0 fruit=2" "1 players=2 fruit=7" "1 players=4 fruit=6" "1 players=8 fruit=20"
	"0 sabbath=1" "1 players=2 sabbath=1" "1 players=4 sabbath=1" "1 players=8 sabbath=1" "0 fruit=8 sabbath=1" "1 players=2 fruit=8 sabbath=1" "1 players=4 fruit=13 sabbath=1" "1 players=8 fruit=34 sabbath=1")
[ $# -gt 0 ] || { for c in "${CREWS[@]}"; do for r in "${RESTS[@]}"; do C+=("$c land=dress$r" "$c land=subdue$r"); done; done
	C+=("0 fruit=1 land=dress" "0 fruit=2 land=subdue" "1 players=2 fruit=2 land=dress" "1 players=2 fruit=6 land=subdue" "1 players=4 fruit=9 land=dress" "1 players=4 fruit=19 land=subdue" "1 players=8 fruit=45 land=dress" "1 players=8 fruit=14 land=subdue"
		"0 fruit=8 land=dress sabbath=1" "0 fruit=8 land=subdue sabbath=1" "1 players=2 fruit=2 land=dress sabbath=1" "1 players=2 fruit=2 land=subdue sabbath=1" "1 players=4 fruit=18 land=dress sabbath=1" "1 players=4 fruit=21 land=subdue sabbath=1" "1 players=8 fruit=48 land=dress sabbath=1" "1 players=8 fruit=13 land=subdue sabbath=1"
		"1 players=8 land=mixed" "1 players=8 fruit=38 land=mixed" "1 players=8 land=mixed sabbath=1" "1 players=8 fruit=36 land=mixed sabbath=1"); }
ORDERS=(8 8 24 64); WAYS=("" " land=dress" " land=subdue" " land=mixed")   # the more people, the closer to the limit
[ -z "$ALL" ] || { C=(); for i in "${!CREWS[@]}"; do for w in "${WAYS[@]}"; do for r in "${RESTS[@]}"; do for ((o = 1; o <= ORDERS[i]; o++)); do C+=("${CREWS[i]} fruit=$o$w$r"); done; done; done; done; }
for c in "${C[@]}"; do   # as many at a time as there are cores
	while [ "$(jobs -pr | wc -l)" -ge "${JOBS:-$(nproc)}" ]; do sleep 0.1; done
	{ timeout 100 "$G" --headless --path . -s tests/balance_sim.gd -- $c "$@" >"$D/${c//[ =]/}" 2>&1 || echo "$c" >>"$D/.bad"; } &
done
minutes() { sed -nE 's/.*BALANCE [A-Z]+, ([0-9]+) min.*/\1/p' "$D/${1//[ =]/}"; }
wait; [ ! -e "$D/.bad" ] || F=1   # not by `wait PID`: over so many runs numbers come back, and the shell forgets who it was
if [ -n "$ALL" ]; then
	for i in "${!CREWS[@]}"; do for w in "${WAYS[@]}"; do for r in "${RESTS[@]}"; do for ((o = 1; o <= ORDERS[i]; o++)); do c="${CREWS[i]} fruit=$o$w$r"; m=$(minutes "$c"); echo "${m:-0} $c"; done | sort -sn | awk 'NR==1 { m = $1; $1 = ""; printf "%5.1f h, %d min:%s%s\n", m / 60, m, $0, (m < 1800 ? "  FAIL" : "") }'; done; done; done
	grep -l "BALANCE FAIL" "$D"/* | sed -E 's/.*\//  FAIL: /'; [ $F = 0 ] && echo "ALL ${#C[@]} OK" || echo "NOT ALL OK"; exit $F
fi
cat "$D"/* | grep -vE '^Godot|^$'
hours() { sed -nE 's/.*: ([0-9.]+) h, earned.*/\1/p' "$D/$1"; }
[ $# -gt 0 ] || for c in "${CREWS[@]}"; do for r in "${RESTS[@]}"; do
	n=${c//[ =]/}; q=${r//[ =]/}; awk -v a="$(hours "${n}landdress$q")" -v b="$(hours "${n}landsubdue$q")" -v c="$c$r" 'BEGIN { m = a < b ? a : b; d = a > 0 && b > 0 ? (a > b ? a - b : b - a) / m * 100 : 999; f = (d > 12); printf "land, %s: dressed %s h, subdued %s h, %.0f %% apart%s\n", c, a, b, d, (f ? "  FAIL" : ""); exit f }' || F=1
done; done
exit $F
