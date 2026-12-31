#!/usr/bin/env bash
# Balance gate: solo and groups of 2, 4 and 8 must land between 30 and 75 hours. Each plain and with fruit, where somebody eats at every
# rank, in the order of gifts that came out shortest (docs/BALANCE.md), and all of it once more with a rest every seventh day. Extra args go to
# the simulator. Without any it also plays both ways of living with the land, and for eight people the mixed way. For no crew may dress or
# subdue take over 12 % longer than the other. With what an altar does when the sun stands still every day. And with two houses as allies, and with all four as sworn enemies. And every crew once without tiers: who raises nothing and learns none of the lessons for it has
# to need at least 10 % longer, whatever their hours.
# ships=1: friends of a finished world send whatever is short, as much as comes ashore. It has to hold with that, too.
# all: every order of fruit for every crew and way, with and without the rest, some 40 minutes on 4 cores. Prints the shortest of each, to be
# grow: a world that somebody else joined after so many hours, and that is one for a group from then on (`Sim.grow`), with=1 after they left again.
# written into the lists below.
# covenants: the second garden, alone and with four, under each of `Data.COVENANTS`: plain and with fruit in four orders, because one row alone moves by
# up to 5 %. Each has to land between 30 and 90 hours, and on average none may be over 15 % away from the first garden, which is as it was.
# HALF=1 takes those who are alone or two, HALF=2 the larger crews: for two machines. Nothing is compared across.
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; D=$(mktemp -d); trap 'rm -rf "$D"' EXIT; F=0
CREWS=("0" "1 players=2" "1 players=4" "1 players=8"); RESTS=("" " sabbath=1"); ALL=; [ "${1:-}" = all ] && { ALL=1; shift; }
C=("0" "1 players=2" "1 players=4" "1 players=8" "0 fruit=4" "1 players=2 fruit=4" "1 players=4 fruit=23" "1 players=8 fruit=43"
	"0 sabbath=1" "1 players=2 sabbath=1" "1 players=4 sabbath=1" "1 players=8 sabbath=1" "0 fruit=3 sabbath=1" "1 players=2 fruit=1 sabbath=1" "1 players=4 fruit=21 sabbath=1" "1 players=8 fruit=54 sabbath=1"
	"0 grow=1" "0 grow=10" "0 grow=20" "0 grow=1 with=4" "0 grow=10 with=4" "0 grow=20 with=4" "0 grow=1 with=1" "0 grow=10 with=1")
SECOND=("0 reserve=1.7" "1 players=4 reserve=3.4"); VOWS=(first summer narrow giants ear swords vine tongues); PLAYS=("" " fruit=1" " fruit=2" " fruit=3" " fruit=4"); VOW=; [ "${1:-}" = covenants ] && { VOW=1; shift; }
[ $# -gt 0 ] || [ "$VOW" ] || { for c in "${CREWS[@]}"; do for r in "${RESTS[@]}"; do C+=("$c land=dress$r" "$c land=subdue$r"); done; done
	C+=("0 fruit=5 land=dress" "0 fruit=1 land=subdue" "1 players=2 fruit=2 land=dress" "1 players=2 fruit=6 land=subdue" "1 players=4 fruit=14 land=dress" "1 players=4 fruit=23 land=subdue" "1 players=8 fruit=59 land=dress" "1 players=8 fruit=16 land=subdue"
		"0 fruit=2 land=dress sabbath=1" "0 fruit=8 land=subdue sabbath=1" "1 players=2 fruit=8 land=dress sabbath=1" "1 players=2 fruit=6 land=subdue sabbath=1" "1 players=4 fruit=8 land=dress sabbath=1" "1 players=4 fruit=6 land=subdue sabbath=1" "1 players=8 fruit=59 land=dress sabbath=1" "1 players=8 fruit=4 land=subdue sabbath=1"
		"1 players=8 land=mixed" "1 players=8 fruit=62 land=mixed" "1 players=8 land=mixed sabbath=1" "1 players=8 fruit=9 land=mixed sabbath=1"
		"0 houses=1" "0 houses=-1" "1 players=4 houses=1" "1 players=4 houses=-1" "1 players=8 fruit=62 land=mixed houses=1" "1 players=8 fruit=62 land=mixed houses=-1"
		"0 fruit=4 wonders=1" "1 players=2 fruit=4 wonders=1" "1 players=4 fruit=23 wonders=1" "1 players=8 fruit=43 wonders=1" "1 players=8 land=mixed wonders=1" "1 players=8 fruit=62 land=mixed wonders=1" "1 players=8 fruit=9 land=mixed sabbath=1 wonders=1"); }
ORDERS=(8 8 24 64); WAYS=("" " land=dress" " land=subdue" " land=mixed")   # the more people, the closer to the limit
[ -z "$ALL" ] || { C=(); for i in "${!CREWS[@]}"; do for w in "${WAYS[@]}"; do for r in "${RESTS[@]}"; do for ((o = 1; o <= ORDERS[i]; o++)); do C+=("${CREWS[i]} fruit=$o$w$r"); done; done; done; done; }
# Land lies as it was left, but for the vine they dress it, and that is compared with the first garden dressed. Last: two stacks of living water came along and are sold.
rows() { case $1 in vine|dressed) echo " land=dress";; gold) echo " gold=38000";; esac; }; vow() { case $1 in dressed|gold) echo first;; *) echo "$1";; esac; }
[ -z "$VOW" ] || { C=(); VOWS+=(dressed gold); for v in "${VOWS[@]}"; do for c in "${SECOND[@]}"; do for q in "${PLAYS[@]}"; do C+=("$c covenant=$(vow $v)$(rows $v)$q"); done; done; done; }
half() { [ -z "${HALF:-}" ] || case "$1 " in *"players=4 "*|*"players=8 "*) [ "$HALF" = 2 ];; *) [ "$HALF" = 1 ];; esac; }
for l in CREWS SECOND C; do declare -n L=$l; for i in "${!L[@]}"; do half "${L[i]}" || unset "L[i]"; done; done; unset -n L
for c in "${C[@]}"; do   # as many at a time as there are cores
	while [ "$(jobs -pr | wc -l)" -ge "${JOBS:-$(nproc)}" ]; do sleep 0.1; done
	{ timeout 100 "$G" --headless --path . -s tests/balance_sim.gd -- $c "$@" >"$D/${c//[ =]/}" 2>&1 || echo "$c" >>"$D/.bad"; } &
done
BARE=(); [ $# -gt 0 ] || [ "$VOW$ALL" ] || for c in "${CREWS[@]}"; do BARE+=("$c" "$c sabbath=1" "$c land=dress"); done
for c in "${BARE[@]}"; do   # these may well fail what the others must pass
	while [ "$(jobs -pr | wc -l)" -ge "${JOBS:-$(nproc)}" ]; do sleep 0.1; done
	{ timeout 100 "$G" --headless --path . -s tests/balance_sim.gd -- $c tiers=0 >"$D/bare${c//[ =]/}" 2>&1 || true; } &
done
minutes() { sed -nE 's/.*BALANCE [A-Z]+, ([0-9]+) min.*/\1/p' "$D/${1//[ =]/}"; }
wait; [ ! -e "$D/.bad" ] || F=1   # not by `wait PID`: over so many runs numbers come back, and the shell forgets who it was
if [ -n "$ALL" ]; then
	for i in "${!CREWS[@]}"; do for w in "${WAYS[@]}"; do for r in "${RESTS[@]}"; do for ((o = 1; o <= ORDERS[i]; o++)); do c="${CREWS[i]} fruit=$o$w$r"; m=$(minutes "$c"); echo "${m:-0} $c"; done | sort -sn | awk 'NR==1 { m = $1; $1 = ""; printf "%5.1f h, %d min:%s%s\n", m / 60, m, $0, (m < 1800 ? "  FAIL" : "") }'; done; done; done
	grep -l "BALANCE FAIL" "$D"/* | sed -E 's/.*\//  FAIL: /'; [ $F = 0 ] && echo "ALL ${#C[@]} OK" || echo "NOT ALL OK"; exit $F
fi
if [ "$VOW" ]; then
	for v in "${VOWS[@]}"; do for c in "${SECOND[@]}"; do for q in "${PLAYS[@]}"; do r="$c covenant=$(vow $v)$(rows $v)$q"; echo "$v ${c%% *} $(minutes "$r")"; done; done; done | awk '
		{ k = $1 $2; m = $3 / 60; if (!n[k]++) { plain[k] = m; if (!seen[$1]++) order[++l] = $1 } if (!m) lost = 1; s[k] += m; if (n[k] == 1 || m < lo[k]) lo[k] = m; if (m > hi[k]) hi[k] = m }
		END { print "hours, plain and the average of five: alone, four"; for (i = 1; i <= l; i++) { v = order[i]; o = v == "vine" ? "dressed" : "first"; f = ""
			p = ""; for (j = 0; j < 2; j++) { k = v j; if (!(k in n)) continue; if (lo[k] < 30 || hi[k] > 90) f = "  FAIL, not within 30 to 90 h"; d[j] = (s[k] / s[o j] - 1) * 100; if (d[j] > 15 || d[j] < -15) f = f "  FAIL, too far from the others"; p = p sprintf("  %5.1f %5.1f (%+.0f %%)", plain[k], s[k] / n[k], d[j]) }
			if (f) bad = 1; printf "%-9s%s%s\n", v, p, f }
			exit bad || lost }' || F=1
	grep -l "BALANCE FAIL" "$D"/* | sed -E 's/.*\//  FAIL: /'; [ $F = 0 ] && echo "ALL ${#C[@]} OK" || echo "NOT ALL OK"; exit $F
fi
cat "$D"/[!b]* | grep -vE '^Godot|^$'
hours() { sed -nE 's/.*: ([0-9.]+) h, earned.*/\1/p' "$D/$1"; }
mean() { local r; for r in "" sabbath1 landdress; do hours "$1$r"; done | awk '{ s += $1 } END { printf "%.1f", (NR == 3 ? s / 3 : 0) }'; }   # as in docs/BALANCE.md. A single run moves by up to 15 % when anything new can be learned
[ ${#BARE[@]} = 0 ] || for c in "${CREWS[@]}"; do
	awk -v a="$(mean "${c//[ =]/}")" -v b="$(mean "bare${c//[ =]/}")" -v c="$c" 'BEGIN { f = !(a > 0 && b >= a * 1.1); printf "tiers, %s: with %s h, without %s h%s\n", c, a, b, (f ? "  FAIL" : ""); exit f }' || F=1
done
[ $# -gt 0 ] || for c in "${CREWS[@]}"; do for r in "${RESTS[@]}"; do
	n=${c//[ =]/}; q=${r//[ =]/}; awk -v a="$(hours "${n}landdress$q")" -v b="$(hours "${n}landsubdue$q")" -v c="$c$r" 'BEGIN { m = a < b ? a : b; d = a > 0 && b > 0 ? (a > b ? a - b : b - a) / m * 100 : 999; f = (d > 12); printf "land, %s: dressed %s h, subdued %s h, %.0f %% apart%s\n", c, a, b, d, (f ? "  FAIL" : ""); exit f }' || F=1
done; done
exit $F
