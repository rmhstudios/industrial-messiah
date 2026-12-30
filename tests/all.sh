#!/usr/bin/env bash
# all.sh [NAME ...] : every test that needs neither Windows nor a Mac, as many side by side as this machine has cores for. Without a name all of them.
# CI only builds, and tries what needs a real Windows. So whoever wants to merge runs this, best while CI builds: neither waits for the other.
# All of them on a commit without other changes: the commit gets the status "tests" on GitHub, also "pending" from the start. main publishes nothing without it: it
# waits for one that is pending, and runs this script itself where there is none, see tools/ci/tested.sh. Not pushed yet: --sign says it afterwards, without testing again.
# Merge main into the branch first. The status is about these very files, and any other ones are tested again on main.
cd "$(dirname "$0")/.."; export GODOT=${GODOT:-godot}; CORES=${CORES:-$(nproc 2> /dev/null || sysctl -n hw.ncpu)}; T0=$SECONDS; KEEP=$(git rev-parse --path-format=absolute --git-common-dir)/tested; mkdir -p "$KEEP"
# A suite that has passed on this machine with the same files is not run again. FORCE=1 runs it all the same.
# name | cores it keeps busy | what is run | which files it looks at besides tests/*.gd, tests/*.py and its own script. Empty: everything but words and pictures for people.
# Those with "all" measure time and have the machine to themselves. The longest first, so that none is left alone at the end.
RULES='scripts native project.godot :!scripts/client :!scripts/rt scripts/client/player.gd'
SUITES="frames|all|LIMIT_MS=40 tests/frames.sh|
feel|all|tests/feel.sh|
leviathan|1|tests/leviathan.sh|
covenants|2|tests/balance.sh covenants|$RULES
crew|2|tests/crew.sh|
play|1|LIMIT=900 tests/play.sh|
client|2|PART=client LIMIT=600 tests/run.sh|
unit|2|PART=unit LIMIT=600 tests/run.sh|
flood|1|tests/flood.sh|
balance|2|tests/balance.sh|$RULES
rust|2|(cd native \&\& cargo test --locked)|native
net|1|tests/net.sh|
saves|1|tests/saves.sh|
ui|1|tests/ui.sh|
pad|1|tests/pad.sh|
voice|1|tests/voice.sh|
server|1|tests/server.sh|
opening|1|tests/opening.sh|
discord|1|tests/discord.sh|
raid|1|tests/raid.sh|
tow|1|tests/tow.sh|
password|1|tests/password.sh|
defence|1|tests/defence.sh|
title|1|tests/title.sh|
check|1|tools/check.sh \&\& tests/metal.sh|. :!tests
dye|1|tests/dye.sh|"
SUITES=${SUITES//\\&/&}
# What git calls the files a suite looks at, all together. Nothing if one of them has been changed since the last commit.
files() { # COMMAND PATHS
	local own; own=$(grep -oE 'tests/[a-z]+\.sh' <<< "$1" | xargs); local -a w; read -ra w <<< "${2:-. :!docs :!*.md :!.github :!media :!tools :!tests tools/lag_proxy.py}"
	for v in "${w[*]}" "tests/*.gd tests/*.py tests/crew tests/data tests/all.sh $own"; do read -ra w <<< "$v"; [ -z "$(git status --porcelain -- "${w[@]}")" ] || return; git ls-files -s -- "${w[@]}"; done | { cat; "$GODOT" --version; } | git hash-object --stdin; }
say() { # STATE TEXT: the status of this commit. Without GitHub, or before the commit is pushed, nothing happens
	local r; r=$(git remote get-url origin | sed -E 's#(\.git)?/?$##; s#.*[:/]([^/]+/[^/]+)$#\1#'); gh api -X POST "repos/$r/statuses/$(git rev-parse HEAD)" -f state="$1" -f context=tests -f description="$2" > /dev/null 2>&1; }
clean() { [ -z "$(git status --porcelain)" ]; }
TREE=$(git rev-parse 'HEAD^{tree}')
if [ "$1" = --sign ]; then [ -f "$KEEP/$TREE" ] && say success "$(cat "$KEEP/$TREE")" && echo "Signed" && exit; echo "These files have not passed here, or the commit is not on GitHub"; exit 1; fi
D=$(mktemp -d); trap 'kill $(jobs -pr) 2> /dev/null; wait; [ -z "$WHOLE" ] || say error "stopped"; rm -rf "$D"' EXIT; trap 'exit 130' INT TERM; WHOLE=
[ $# != 0 ] || ! clean || { WHOLE=1; say pending "running since $(date -u +%H:%M) UTC"; }
for n in "$@"; do grep -q "^$n|" <<< "$SUITES" || { echo "No suite $n. There are: $(cut -d '|' -f 1 <<< "$SUITES" | xargs)"; exit 1; }; done
{ tools/build_native.sh && tools/ci/import.sh; } > "$D/ready" 2>&1 || { tail -n 30 "$D/ready"; [ -z "$WHOLE" ] || say failure "does not build"; WHOLE=; exit 1; }
free=$CORES; port=26000; R=0; BAD=; declare -A NEED; declare -A SEEN; todo=(); N=0
while IFS='|' read -r n c x w; do
	[ $# = 0 ] || [[ " $* " == *" $n "* ]] || continue; N=$((N + 1)); SEEN[$n]=$(files "$x" "$w")
	if [ -z "${FORCE:-}" ] && [ -n "${SEEN[$n]}" ] && [ -f "$KEEP/$n-${SEEN[$n]}" ]; then printf '%-10s ok     as before\n' "$n"; else todo+=("$n|$c|$x|$w"); fi
done <<< "$SUITES"
# Its own folder for saves and settings, its own ports: so none sees another.
start() { local n=$1 c=$2 x=$3; echo "$x|$4" > "$D/$n.what"; mkdir -p "$D/$n.home" "$D/$n.tmp"; NEED[$n]=$c; free=$((free - c)); ( export XDG_DATA_HOME="$D/$n.home" TMPDIR="$D/$n.tmp" PORT=$port JOBS=$c; TIMEFORMAT='%R %U %S'; { time eval "$x" > "$D/$n.log" 2>&1; } 2> "$D/$n.time"; echo $? > "$D/$n.r_"; mv "$D/$n.r_" "$D/$n.r" ) & port=$((port + 200)); }
while [ ${#todo[@]} != 0 ] || [ ${#NEED[@]} != 0 ]; do
	for i in "${!todo[@]}"; do IFS='|' read -r n c x w <<< "${todo[$i]}"; [ "$c" != all ] || c=$CORES; [ "$c" -le "$CORES" ] || c=$CORES; if [ "$c" -le $free ]; then start "$n" "$c" "$x" "$w"; unset "todo[$i]"; fi; done
	sleep 0.2
	for n in "${!NEED[@]}"; do [ -f "$D/$n.r" ] || continue; free=$((free + NEED[$n])); unset "NEED[$n]"; r=$(cat "$D/$n.r"); read -r a b c < "$D/$n.time"
		printf '%-10s %s %4.0f s, %4.0f s of work\n' "$n" "$([ "$r" = 0 ] && echo 'ok    ' || echo FAILED)" "$a" "$(awk "BEGIN{print $b + $c}")"; IFS='|' read -r x w < "$D/$n.what"
		if [ "$r" = 0 ]; then h=${SEEN[$n]}; [ -z "$h" ] || [ "$h" != "$(files "$x" "$w")" ] || touch "$KEEP/$n-$h"; continue; fi; { R=1; BAD+=" $n"; tail -n "${LINES_:-60}" "$D/$n.log" | sed 's/^/    /'; }; done
done
S="$N suites in $((SECONDS - T0)) s"
if [ $R = 0 ]; then echo "ALL OK, $S"; else echo "FAILED:$BAD, $S"; fi
if [ "$WHOLE" ]; then
	WHOLE=; if ! clean || [ "$(git rev-parse 'HEAD^{tree}')" != "$TREE" ]; then say error "the files changed meanwhile"; echo "The files changed meanwhile, so it says nothing about this commit"; exit 1; fi
	if [ $R = 0 ]; then echo "$S" > "$KEEP/$TREE"; say success "$S" || echo "Not on GitHub yet: push, then tests/all.sh --sign"; else say failure "failed:$BAD"; fi
fi
exit $R
