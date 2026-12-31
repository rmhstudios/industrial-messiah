#!/usr/bin/env bash
# all.sh [NAME ...] : every test that needs neither Windows nor a Mac, as many side by side as this machine has cores for. Without a name all of them.
# CI only builds, and tries what needs a real Windows. So whoever wants to merge runs this, best while CI builds: neither waits for the other.
# All of them on a commit without other changes: the pull request says so in the last line of its description, and "running" from the start. main publishes nothing without
# that line: it waits while they are running, and runs this script itself where nobody has, see tools/ci/tested.sh. No pull request yet: --sign writes it afterwards.
# The line is about these very files. If main has moved since, it tests the mix by itself: no reason to merge main in and run this again, see "Pull requests" in CLAUDE.md.
cd "$(dirname "$0")/.."; export GODOT=${GODOT:-godot}; CORES=${CORES:-$(nproc 2> /dev/null || sysctl -n hw.ncpu)}; T0=$SECONDS; KEEP=$(git rev-parse --path-format=absolute --git-common-dir)/tested; mkdir -p "$KEEP"
# --part 2/5: the second of five shares of all of them, about the same work in each, for as many machines. Only all shares together are all. The pull request is not told.
# A suite that has passed with the same files, on this machine or in a green run of main, is not run again. FORCE=1 runs it all the same.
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
files() { # COMMAND PATHS [INDEX]: that of another commit, and then what is on the disk does not matter
	local -a w=() v; read -ra w <<< "${2:-. :!docs :!*.md :!.github :!media :!tools :!tests}"
	read -ra v <<< "tests/*.gd tests/*.py tests/crew tests/data tools/lag_proxy.py scripts/client/player.gd $(grep -oE 'tests/[a-z]+\.sh' <<< "$1" | xargs)"
	[ -n "${3:-}" ] || [ -z "$(git status --porcelain -- "${w[@]}"; git status --porcelain -- "${v[@]}")" ] || return
	[ -z "${3:-}" ] || local -x GIT_INDEX_FILE=$3
	{ git ls-files -s -- "${w[@]}"; git ls-files -s -- "${v[@]}"; echo "$1"; "$GODOT" --version; } | git hash-object --stdin; }
# Marks for the suites that the last green runs of main went through, as if they had passed here. Not what was waived there, or run in another way. Offline there are none.
main_passed() {
	local c n x w i=$D/index r; local -a p; read -ra p <<< "$RULES"; git fetch -q origin main 2> /dev/null || return
	for c in $(gh api "repos/$(repo)/actions/workflows/build.yml/runs?branch=main&event=push&status=success&per_page=3" --jq '.workflow_runs[].head_sha' 2> /dev/null); do
		GIT_INDEX_FILE=$i git read-tree "$c" 2> /dev/null || continue; r=$(GIT_INDEX_FILE=$i git ls-files -s -- "${p[@]}" | git hash-object --stdin)
		git show "$c:tests/all.sh" > "$D/theirs"; git show "$c:tests/waived" > "$D/waived" 2> /dev/null
		while IFS='|' read -r n _ _ x w; do ! grep -qxF "$n $r" "$D/waived" && grep -qF "|$x|" "$D/theirs" && touch "$KEEP/$n-$(files "$x" "$w" "$i")"; done <<< "$SUITES"
	done; }
repo() { git remote get-url origin | sed -E 's#(\.git)?/?$##; s#.*[:/]([^/]+/[^/]+)$#\1#'; }
say() { # passed|running|failed TEXT: one line in the pull request, for tools/ci/tested.sh. Without one, or before this commit is pushed, nothing happens
	local r h n; r=$(repo); h=$(git rev-parse HEAD)
	n=$(gh api "repos/$r/pulls?state=all&head=${r%/*}:$(git branch --show-current)&per_page=1" --jq ".[] | select(.head.sha == \"$h\") | .number" 2> /dev/null); [ -n "$n" ] || return 1
	gh api "repos/$r/pulls/$n" --jq '.body // ""' | tr -d '\r' | sed '/^Tests: .* on `[0-9a-f]*`$/d' > "$KEEP/body" && [ -z "$(tail -n 1 "$KEEP/body")" ] || echo >> "$KEEP/body"
	echo "Tests: $1, $2, on \`$TREE\`" >> "$KEEP/body"; gh api -X PATCH "repos/$r/pulls/$n" -F body=@"$KEEP/body" > /dev/null 2>&1; }
clean() { [ -z "$(git status --porcelain)" ]; }
TREE=$(git rev-parse 'HEAD^{tree}')
if [ "$1" = --rules ]; then rules; exit; fi   # what stands behind a name in tests/waived
if [ "$1" = --sign ]; then [ -f "$KEEP/$TREE" ] && say passed "$(cat "$KEEP/$TREE")" && echo "Signed" && exit; echo "These files have not passed here, or no pull request has this commit"; exit 1; fi
D=$(mktemp -d); trap 'kill $(jobs -pr) 2> /dev/null; wait; [ -z "$WHOLE" ] || say failed "stopped"; rm -rf "$D"' EXIT; trap 'exit 130' INT TERM; WHOLE=; PART=
# The longest first, each to the share that has the least so far.
if [ "$1" = --part ]; then
	PART=$2; [[ $PART =~ ^([1-9])/([1-9])$ ]] && [ "${BASH_REMATCH[1]}" -le "${BASH_REMATCH[2]}" ] || { echo "--part 1/5 is the first of five"; exit 1; }
	read -ra names <<< "$(sort -t '|' -k3,3nr -k1,1 <<< "$SUITES" | awk -F '|' -v k="${PART%/*}" -v n="${PART#*/}" '{ b = 1; for (i = 2; i <= n; i++) if (w[i] < w[b]) b = i; w[b] += $3; if (b == k) printf "%s ", $1 }')"
	set -- "${names[@]}"; echo "Part $PART: $*"
fi
[ $# != 0 ] || ! clean || { WHOLE=1; say running "since $(date -u +%H:%M) UTC"; }
for n in "$@"; do grep -q "^$n|" <<< "$SUITES" || { echo "No suite $n. There are: $(cut -d '|' -f 1 <<< "$SUITES" | xargs)"; exit 1; }; done
[ -n "${FORCE:-}" ] || [ $# != 0 ] || main_passed
free=$CORES; port=26000; R=0; BAD=; declare -A NEED; declare -A SEEN; todo=(); N=0; OUT=
while IFS='|' read -r n c _ x w; do
	[ $# = 0 ] || [[ " $* " == *" $n "* ]] || continue
	if { [ $# = 0 ] || [ "$PART" ]; } && waived "$n"; then printf '%-10s left out, see tests/waived\n' "$n"; OUT+=" $n"; continue; fi
	N=$((N + 1)); SEEN[$n]=$(files "$x" "$w")
	if [ -z "${FORCE:-}" ] && [ -n "${SEEN[$n]}" ] && [ -f "$KEEP/$n-${SEEN[$n]}" ]; then printf '%-10s ok     as before\n' "$n"; else todo+=("$n|$c|$x|$w"); fi
done <<< "$SUITES"
[ ${#todo[@]} = 0 ] || { tools/build_native.sh && tools/ci/import.sh; } > "$D/ready" 2>&1 || { tail -n 30 "$D/ready"; [ -z "$WHOLE" ] || say failed "does not build"; WHOLE=; exit 1; }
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
if [ "$WHOLE" ]; then
	WHOLE=; if ! clean || [ "$(git rev-parse 'HEAD^{tree}')" != "$TREE" ]; then say failed "the files changed meanwhile"; echo "The files changed meanwhile, so it says nothing about this commit"; exit 1; fi
	if [ $R = 0 ]; then echo "$S" > "$KEEP/$TREE"; say passed "$S" || echo "No pull request has this commit yet. Once one does: tests/all.sh --sign"; else say failed "${BAD# }"; fi
fi
exit $R
