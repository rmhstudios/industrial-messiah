#!/usr/bin/env bash
# Two real clients play a scene together: tests/crew/NAME.gd, one part for the host and one for the guest. See tests/crew_bot.gd for what a scene can do.
# Usage: tests/crew.sh [scene ...]   Without a name all of them. JOBS scenes at a time, one for every core.
# The two games take turns, one picture each, and a picture is 1/60 s however long it takes, see tests/crew_pair.gd. So nobody waits for the wall, a slow
# machine sees what a quick one sees, and a pair of games needs one core. It plays one scene after the other, each in a world of its own: the engine starts once per pair and not per scene.
# SHARE=1/2 takes every other one of them, 2/2 the rest: for two machines. Only all shares together are all.
# LAG=one way ms puts tools/lag_proxy.py between the two, with JITTER=ms and LOSS=% (30 and 2). A line is late by the wall, so then every scene has two games of its own that
# run side by side at 60 pictures a second, a pair for every two cores. WALL=1 is the same on a straight line.
cd "$(dirname "$0")/.." || exit 1; G=${GODOT:-godot}; P=${PORT:-24850}; LAG=${LAG:-0}; WALL=${WALL:-}; [ "$LAG" = 0 ] || WALL=1; D=$(mktemp -d); export CREW_DIR=$D; R=0
SHARE=${SHARE:-1/1}; [[ $SHARE =~ ^([1-9])/([1-9])$ ]] && [ "${SHARE%/*}" -le "${SHARE#*/}" ] || { echo "SHARE is 1/4 to 4/4 or the like"; exit 1; }
JOBS=${JOBS:-$(($(nproc 2> /dev/null || sysctl -n hw.ncpu) / (${WALL:-0} + 1)))}; [ "$JOBS" -ge 1 ] || JOBS=1
LONGEST=${LONGEST:-${WALL:+120}}; LONGEST=${LONGEST:-300}   # seconds on the wall. A bot gives up by itself after 100 of the game, this is for one that cannot
LONG="race helper flood multitude console carry orders chariots"   # the longest. They begin, so that no machine is left with one at the end
BAD='SCRIPT ERROR|Parse Error|handle_crash|^(USER )?ERROR'; LEAK='leaked at exit|still in use'
# Only what this script started and what still runs: the shell keeps the list. `timeout` passes the signal on to its game.
stop() { local p; p=$(jobs -pr); [ -n "$p" ] && kill $p 2>/dev/null; wait 2>/dev/null; }
trap stop EXIT; trap 'exit 130' INT; trap 'exit 143' TERM HUP
runs() { jobs -pr | grep -qx "$1"; }
errors() { grep -vE "$LEAK" "$1" | grep -E -A4 "$BAD" | grep -vE "backtrace \(most|^--"; }
# How a game ended, into `how`: "" is the only good way. Not in a subshell, which may not ask for the exit code.
ended() {
	if [ -z "$2" ]; then how[$1]="was not started"; return; fi
	if runs "$2"; then how[$1]=${late:-still ran and was ended}; return; fi
	wait "$2"; case $? in 0) how[$1]=;; 124) how[$1]="still ran after an hour";; 13[0-9]|14[0-9]) how[$1]="crashed or was killed";; *) how[$1]="quit with an error";; esac
}
broken() { [ -n "$(errors "$1.host"; errors "$1.guest")" ]; }
# Simulated, nobody makes the footprints and wakes in the ground: only a picture, and near a serpent three quarters of all work.
game() { local l=$1 part=$2 pace=(--fixed-fps 60) more=(--set-sand 0); shift 2; [ -z "$WALL" ] || { pace=(--max-fps 60); more=(); }; exec timeout -k 5 3600 "$G" --headless --path . "${pace[@]}" -- --nosave --set-pranked true "${more[@]}" --bot crew --part "$part" "$@" > "$l.$part" 2>&1; }
# What the two said during the scene they began as the $1st. last: with it they ended, so how they ended is about this one.
judge() {
	local i=$1 last=$2 s bad=0 q; s=$(grep '^CREW host begins ' "$L.host" | sed -n "${i}p" | cut -d ' ' -f 4); [ -n "$s" ] || return
	for q in host guest; do awk -v i="$i" '/^CREW [a-z]+ begins /{n++} n == i || !n && i == 1' "$L.$q" > "$D/$s.$q"; done; [ -n "$last" ] || local -A how=(); [ -z "$line" ] || bad=1
	for q in host guest; do grep -q "^CREW $q OK" "$D/$s.$q" && [ -z "$(errors "$D/$s.$q")" ] && [ -z "${how[$q]}" ] || bad=1; done
	echo "${s#*.} $([ $bad = 0 ] && echo OK || echo FAILED), $((SECONDS - t0)) s" >> "$D/$s.said"
	if [ $bad = 1 ]; then
		[ -z "$line" ] || echo "  proxy: $line"
		for q in host guest; do
			{ grep -E '^ +[0-9.]+ s +FAIL|^CREW .* stops' "$D/$s.$q"; errors "$D/$s.$q"; grep -qE '^CREW .* (FAILED|stops)' "$D/$s.$q" || [ -z "${how[$q]}" ] || echo "${how[$q]}$(grep -E "^ +[0-9.]+ s |^CREW" "$D/$s.$q" | tail -n 1 | sed -E 's/^ */. Last: /')"; } | sed -E "s/^ */  $q: /"
		done; [ -z "$had" ] || echo "  the same two games had played before:$had"; touch "$D/failed"
	fi >> "$D/$s.said"
	cat "$D/$s.said"; had+=" ${s#*.}"; t0=$SECONDS
}
# Two games, and two new ones after a scene that failed, until nothing is left in the pool. With a scene: only that one, on the wall.
pair() {
	local n=$1 s=$2 port=$((P + $1 * 2)) k=0 A B X to L c done_ gone t0 had line late how_; local -A how
	while :; do
		k=$((k + 1)); L=$D/pair$n.$k; A='' B='' X='' line='' late='' had='' c=0 done_=0 gone=0 t0=$SECONDS to=$port how=(); touch "$L.host" "$L.guest"; how_=(--pool "$D/pool" --turns "$port"); [ -z "$s" ] || how_=(--scene "$s")
		game "$L" host "${how_[@]}" --port "$port" & A=$!
		if [ -n "$s" ]; then while runs $A && ! grep -q '^CREW host ready' "$L.host" && ! broken "$L"; do sleep 0.1; done; fi
		if [ "$LAG" != 0 ]; then
			to=$((port + 1)); python3 tools/lag_proxy.py $to "$port" "$LAG" "${JITTER:-30}" "${LOSS:-2}" > "$L.proxy" 2>&1 & X=$!
			while runs $X && ! grep -q '^PROXY ready' "$L.proxy"; do sleep 0.1; done
		fi
		if runs $A && ! broken "$L" && { [ "$LAG" = 0 ] || runs $X; }; then
			game "$L" guest "${how_[@]}" --port "$to" & B=$!
			# a script error can leave a scene waiting for good, and so can the other game being gone: 5 s, then it is over
			while runs $A || runs $B; do
				broken "$L" && { sleep 0.5; break; }; runs $A && runs $B || [ $((gone += 1)) -lt 25 ] || break; sleep 0.2
				if [ "$(grep -c '^CREW host begins ' "$L.host")" -gt $((done_ + 1)) ]; then done_=$((done_ + 1)); judge $done_; fi
				[ $((SECONDS - t0)) -lt $LONGEST ] || { late="still ran after $LONGEST s"; break; }
			done
		fi
		[ "$LAG" = 0 ] || runs $X || line="$(grep -q '^PROXY ready' "$L.proxy" && echo stopped || echo "did not start"): $(tail -n 1 "$L.proxy")"
		ended host "$A"; ended guest "$B"; stop; c=$(grep -c '^CREW host begins ' "$L.host")
		if [ "$c" = 0 ]; then echo "two games did not begin: ${how[host]:-the host left}, ${how[guest]:-the guest left}"; touch "$D/failed"; for q in host guest; do errors "$L.$q"; tail -n 3 "$L.$q"; done | sed 's/^/  /'; return; fi
		# shellcheck disable=SC2046  # the words are meant to be split
		while [ $done_ -lt "$c" ]; do done_=$((done_ + 1)); judge $done_ $([ $done_ = "$c" ] && echo last); done
		[ -z "$s" ] && [ -n "$(ls "$D/pool")" ] || return
	done
}
if [ $# -eq 0 ]; then
	# shellcheck disable=SC2046  # the words are meant to be split
	set -- $LONG $(for f in tests/crew/*.gd; do f=$(basename "$f" .gd); [[ " $LONG " == *" $f "* ]] || echo "$f"; done)
	# shellcheck disable=SC2046  # the words are meant to be split
	set -- $(printf '%s\n' "$@" | awk -v i="${SHARE%/*}" -v n="${SHARE#*/}" 'NR % n == i % n')
fi
mkdir "$D/pool" "$D/pool.taken"; n=0; all=()
for s in "$@"; do s=$(basename "$s" .gd); [ -f "tests/crew/$s.gd" ] || { echo "no scene $s"; R=1; continue; }; n=$((n + 1)); s=$(printf %03d.%s $n "$s"); all+=("$s"); touch "$D/pool/$s"; done
[ $n -ge "$JOBS" ] || JOBS=$n
if [ -n "$WALL" ]; then
	i=0; for s in "${all[@]}"; do i=$((i + 1)); while [ "$(jobs -pr | wc -l)" -ge "$JOBS" ]; do sleep 0.1; done; (trap stop EXIT; pair $i "$s") & done   # a shell of its own, so that it ends no games but its own
else for i in $(seq 1 "$JOBS"); do (trap stop EXIT; pair $i) & done; fi; wait
for s in "${all[@]}"; do [ -s "$D/$s.said" ] || { echo "${s#*.} did not finish"; R=1; }; done
[ ! -e "$D/failed" ] || R=1
[ $R = 0 ] && [ -z "${KEEP:-}" ] && rm -rf "$D" || echo "logs: $D"; exit $R
