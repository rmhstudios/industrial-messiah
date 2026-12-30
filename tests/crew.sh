#!/usr/bin/env bash
# Two real clients play a scene together: tests/crew/NAME.gd, one part for the host and one for the guest. See tests/crew_bot.gd for what a scene can do.
# Usage: tests/crew.sh [scene ...]   Without a name all of them. JOBS scenes at a time, one for every two cores: a scene is two games and needs a little more than one.
# SHARE=2/4 takes the second quarter of all of them: machines share them on GitHub, see .github/workflows/build.yml. Only all shares together are all.
# LAG=one way ms puts tools/lag_proxy.py between the two, with JITTER=ms and LOSS=% (30 and 2). Default 0: straight.
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; P=${PORT:-24850}; LAG=${LAG:-0}; D=$(mktemp -d); export CREW_DIR=$D; R=0
SHARE=${SHARE:-1/1}; [[ $SHARE =~ ^([1-9])/([1-9])$ ]] && [ "${SHARE%/*}" -le "${SHARE#*/}" ] || { echo "SHARE is 1/4 to 4/4 or the like"; exit 1; }
JOBS=${JOBS:-$(($(nproc 2> /dev/null || sysctl -n hw.ncpu) / 2))}; [ "$JOBS" -ge 1 ] || JOBS=1
LONG="race orders carry chariots whirl helper flood multitude"   # a minute each. They begin, so that no machine is left with one at the end
BAD='SCRIPT ERROR|Parse Error|handle_crash|^(USER )?ERROR'; LEAK='leaked at exit|still in use'
# Only what this script started and what still runs: the shell keeps the list. `timeout` passes the signal on to its game.
stop() { local p; p=$(jobs -pr); [ -n "$p" ] && kill $p 2>/dev/null; wait 2>/dev/null; }
trap stop EXIT; trap 'exit 130' INT; trap 'exit 143' TERM HUP
runs() { jobs -pr | grep -qx "$1"; }
errors() { grep -vE "$LEAK" "$1" | grep -E -A4 "$BAD" | grep -vE "backtrace \(most|^--"; }
# How a game ended, into `how`: "" is the only good way. Not in a subshell, which may not ask for the exit code.
ended() {
	if [ -z "$2" ]; then how[$1]="was not started"; return; fi
	if runs "$2"; then how[$1]="still ran and was ended"; return; fi
	wait "$2"; case $? in 0) how[$1]=;; 124) how[$1]="still ran after 120 s";; 13[0-9]|14[0-9]) how[$1]="crashed or was killed";; *) how[$1]="quit with an error";; esac
}
broken() { [ -n "$(errors "$D/$1.host"; errors "$D/$1.guest")" ]; }
game() { local s=$1 part=$2; shift 2; exec timeout -k 5 120 "$G" --headless --path . --max-fps 60 -- --nosave --set-pranked true --bot crew --scene "$s" --part "$part" "$@" > "$D/$s.$part" 2>&1; }
play() {
	local s=$1 port=$P to=$P n=0 bad=0 t0=$SECONDS A= B= X= line=; local -A how=(); touch "$D/$s.host" "$D/$s.guest"
	game "$s" host --host x --name Host --id 00000000000000aa --port "$port" & A=$!
	while runs $A && ! grep -q '^CREW host ready' "$D/$s.host" && ! broken "$s"; do sleep 0.1; done
	if [ "$LAG" != 0 ]; then
		to=$((port + 1)); python3 tools/lag_proxy.py $to "$port" "$LAG" "${JITTER:-30}" "${LOSS:-2}" > "$D/$s.proxy" 2>&1 & X=$!
		while runs $X && ! grep -q '^PROXY ready' "$D/$s.proxy"; do sleep 0.1; done
	fi
	if runs $A && ! broken "$s" && { [ "$LAG" = 0 ] || runs $X; }; then
		game "$s" guest --join "127.0.0.1:$to" --name Guest --id 00000000000000bb & B=$!
		# a script error can leave a scene waiting for good, and so can the other game being gone: 5 s, then it is over
		while runs $A || runs $B; do broken "$s" && { sleep 0.5; break; }; runs $A && runs $B || [ $((n += 1)) -lt 25 ] || break; sleep 0.2; done
	fi
	[ "$LAG" = 0 ] || runs $X || { bad=1; line="$(grep -q '^PROXY ready' "$D/$s.proxy" && echo stopped || echo "did not start"): $(tail -n 1 "$D/$s.proxy")"; }
	ended host "$A"; ended guest "$B"; stop
	for q in host guest; do grep -q "^CREW $q OK" "$D/$s.$q" && [ -z "$(errors "$D/$s.$q")" ] && [ -z "${how[$q]}" ] || bad=1; done
	echo "$s $([ $bad = 0 ] && echo OK || echo FAILED), $((SECONDS - t0)) s"; [ $bad = 0 ] && return
	[ -z "$line" ] || echo "  proxy: $line"
	for q in host guest; do
		{ grep -E '^ +[0-9.]+ s +FAIL|^CREW .* stops' "$D/$s.$q"; errors "$D/$s.$q"; grep -qE '^CREW .* (FAILED|stops)' "$D/$s.$q" || [ -z "${how[$q]}" ] || echo "${how[$q]}$(grep -E "^ +[0-9.]+ s |^CREW" "$D/$s.$q" | tail -n 1 | sed -E 's/^ */. Last: /')"; } | sed -E "s/^ */  $q: /"
	done; R=1
}
if [ $# -eq 0 ]; then
	set -- $LONG $(for f in tests/crew/*.gd; do f=$(basename "$f" .gd); [[ " $LONG " == *" $f "* ]] || echo "$f"; done)
	set -- $(printf '%s\n' "$@" | awk -v i="${SHARE%/*}" -v n="${SHARE#*/}" 'NR % n == i % n')
fi
for s in "$@"; do
	s=$(basename "$s" .gd); P=$((P + 2)); [ -f "tests/crew/$s.gd" ] || { echo "no scene $s"; R=1; continue; }
	while [ "$(jobs -pr | wc -l)" -ge "$JOBS" ]; do sleep 0.1; done
	(trap stop EXIT; play "$s" > "$D/$s.said"; cat "$D/$s.said"; [ $R = 0 ] || touch "$D/failed") &   # a shell of its own, so that it ends no games but its own
done; wait
for s in "$@"; do s=$(basename "$s" .gd); [ ! -f "tests/crew/$s.gd" ] || [ -s "$D/$s.said" ] || { echo "$s did not finish"; R=1; }; done
[ ! -e "$D/failed" ] || R=1
[ $R = 0 ] && rm -rf "$D" || echo "logs: $D"; exit $R
