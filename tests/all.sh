#!/usr/bin/env bash
# all.sh [NAME ...] : every test that needs neither Windows nor a Mac, as many side by side as this machine has cores for. Without a name all of them.
# CI runs all of them on every pull request, on five machines, and nothing gets into main without. Here one runs those that a change can break, by name, to know sooner.
cd "$(dirname "$0")/.."; export GODOT=${GODOT:-godot}; CORES=${CORES:-$(nproc 2> /dev/null || sysctl -n hw.ncpu)}; T0=$SECONDS; KEEP=$(git rev-parse --path-format=absolute --git-common-dir)/tested; mkdir -p "$KEEP"
# --part 2/5: the second of five shares of all of them, about the same work in each, for as many machines. Only all shares together are all.
# A suite that has passed on this machine with the same files is not run again. FORCE=1 runs it all the same.
# name | cores it keeps busy | seconds of work on GitHub's machines, only to share them out | what is run | which files it looks at besides those of the tests, see `files`. Empty: everything but words and pictures for people.
# Those with "all" measure time and have the machine to themselves. The longest first, so that none is left alone at the end.
RULES='scripts native project.godot :!scripts/client :!scripts/rt'
SUITES="frames|all|24|LIMIT_MS=40 tests/frames.sh|
feel|all|47|tests/feel.sh|
leviathan|1|319|tests/leviathan.sh|
covenants|2|1262|tests/balance.sh covenants|$RULES
crew|2|1158|tests/crew.sh|
play|1|499|LIMIT=900 tests/play.sh|
client|2|1100|PART=client LIMIT=1500 tests/run.sh|
unit|2|1161|PART=unit LIMIT=1500 tests/run.sh|
flood|1|404|tests/flood.sh|
balance|2|790|tests/balance.sh|$RULES
rust|2|335|(cd native && cargo test --locked)|native
net|1|240|tests/net.sh|
online|2|627|tests/online.sh|
saves|1|138|tests/saves.sh|
ui|1|146|tests/ui.sh|
pad|1|86|tests/pad.sh|
voice|1|143|tests/voice.sh|
server|1|50|tests/server.sh|
opening|1|39|tests/opening.sh|
discord|1|42|tests/discord.sh|
raid|2|427|tests/raid.sh|
tow|1|134|tests/tow.sh|
password|1|6|tests/password.sh|
defence|1|178|tests/defence.sh|
title|1|28|tests/title.sh|
check|1|19|tools/check.sh && tests/metal.sh && tests/number.sh|. :!tests
dye|1|52|tests/dye.sh|"
# Suites the maintainer has waived, for exactly the rules named in tests/waived. Any change to them, and they run again. Asked for by name they always do.
rules() { local -a w; read -ra w <<< "$RULES"; [ -z "$(git status --porcelain -- "${w[@]}")" ] && git ls-files -s -- "${w[@]}" | git hash-object --stdin; }
waived() { local h; h=$(rules) && [ -f tests/waived ] && grep -qxF "$1 $h" tests/waived; } # SUITE
# What git calls the files a suite looks at, all together. Nothing if one of them has been changed since the last commit.
files() { # COMMAND PATHS
	local -a w=() v; read -ra w <<< "${2:-. :!docs :!*.md :!.github :!media :!tools :!tests}"
	read -ra v <<< "tests/*.gd tests/*.py tests/crew tests/data tools/lag_proxy.py scripts/client/player.gd $(grep -oE 'tests/[a-z]+\.sh' <<< "$1" | xargs)"
	[ -z "$(git status --porcelain -- "${w[@]}"; git status --porcelain -- "${v[@]}")" ] || return
	{ git ls-files -s -- "${w[@]}"; git ls-files -s -- "${v[@]}"; echo "$1"; "$GODOT" --version; } | git hash-object --stdin; }
if [ "$1" = --rules ]; then rules; exit; fi   # what stands behind a name in tests/waived
D=$(mktemp -d); trap 'kill $(jobs -pr) 2> /dev/null; wait; rm -rf "$D"' EXIT; trap 'exit 130' INT TERM; PART=
# The longest first, each to the share that has the least so far.
if [ "$1" = --part ]; then
	PART=$2; [[ $PART =~ ^([1-9])/([1-9])$ ]] && [ "${BASH_REMATCH[1]}" -le "${BASH_REMATCH[2]}" ] || { echo "--part 1/5 is the first of five"; exit 1; }
	read -ra names <<< "$(sort -t '|' -k3,3nr -k1,1 <<< "$SUITES" | awk -F '|' -v k="${PART%/*}" -v n="${PART#*/}" '{ b = 1; for (i = 2; i <= n; i++) if (w[i] < w[b]) b = i; w[b] += $3; if (b == k) printf "%s ", $1 }')"
	set -- "${names[@]}"; echo "Part $PART: $*"
fi
for n in "$@"; do grep -q "^$n|" <<< "$SUITES" || { echo "No suite $n. There are: $(cut -d '|' -f 1 <<< "$SUITES" | xargs)"; exit 1; }; done
free=$CORES; port=26000; R=0; BAD=; declare -A NEED; declare -A SEEN; todo=(); N=0; OUT=
while IFS='|' read -r n c _ x w; do
	[ $# = 0 ] || [[ " $* " == *" $n "* ]] || continue
	if { [ $# = 0 ] || [ "$PART" ]; } && waived "$n"; then printf '%-10s left out, see tests/waived\n' "$n"; OUT+=" $n"; continue; fi
	N=$((N + 1)); SEEN[$n]=$(files "$x" "$w")
	if [ -z "${FORCE:-}" ] && [ -n "${SEEN[$n]}" ] && [ -f "$KEEP/$n-${SEEN[$n]}" ]; then printf '%-10s ok     as before\n' "$n"; else todo+=("$n|$c|$x|$w"); fi
done <<< "$SUITES"
[ ${#todo[@]} = 0 ] || { tools/build_native.sh && tools/ci/import.sh; } > "$D/ready" 2>&1 || { tail -n 30 "$D/ready"; exit 1; }
# Its own folder for saves and settings, its own ports: so none sees another.
start() { local n=$1 c=$2 x=$3; echo "$x|$4" > "$D/$n.what"; mkdir -p "$D/$n.home" "$D/$n.tmp"; NEED[$n]=$c; free=$((free - c)); ( export XDG_DATA_HOME="$D/$n.home" TMPDIR="$D/$n.tmp" PORT=$port JOBS=$c; TIMEFORMAT='%R %U %S'; { time eval "$x" > "$D/$n.log" 2>&1; } 2> "$D/$n.time"; echo $? > "$D/$n.r_"; mv "$D/$n.r_" "$D/$n.r" ) & port=$((port + 200)); }
while [ ${#todo[@]} != 0 ] || [ ${#NEED[@]} != 0 ]; do
	for i in "${!todo[@]}"; do IFS='|' read -r n c x w <<< "${todo[$i]}"; [ "$c" != all ] || c=$CORES; [ "$c" -le "$CORES" ] || c=$CORES; if [ "$c" -le $free ]; then start "$n" "$c" "$x" "$w"; unset "todo[$i]"; fi; done
	sleep 0.2
	for n in "${!NEED[@]}"; do [ -f "$D/$n.r" ] || continue; free=$((free + NEED[$n])); unset "NEED[$n]"; r=$(cat "$D/$n.r"); read -r a b c < "$D/$n.time"
		printf '%-10s %s %4.0f s, %4.0f s of work\n' "$n" "$([ "$r" = 0 ] && echo 'ok    ' || echo FAILED)" "$a" "$(awk "BEGIN{print $b + $c}")"; IFS='|' read -r x w < "$D/$n.what"
		if [ "$r" = 0 ]; then h=${SEEN[$n]}; [ -z "$h" ] || [ "$h" != "$(files "$x" "$w")" ] || touch "$KEEP/$n-$h"; continue; fi; { R=1; BAD+=" $n"; tail -n "${LINES_:-60}" "$D/$n.log" | sed 's/^/    /'; }; done
done
S="$N suites in $((SECONDS - T0)) s"; [ -z "$OUT" ] || S+=", left out as tests/waived says:$OUT"
if [ $R = 0 ]; then echo "ALL OK, $S"; else echo "FAILED:$BAD, $S"; fi
exit $R
