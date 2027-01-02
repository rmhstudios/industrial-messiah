#!/usr/bin/env bash
# all.sh [NAME ...] : every test that needs neither Windows nor a Mac, as many side by side as this machine has cores for. Without a name all of them.
# CI runs those that a change can break, each on a machine of its own. Here one runs them by name, to know sooner.
cd "$(dirname "$0")/.." || exit 1; export GODOT=${GODOT:-godot}; CORES=${CORES:-$(nproc 2> /dev/null || sysctl -n hw.ncpu)}; T0=$SECONDS; KEEP=$(git rev-parse --path-format=absolute --git-common-dir)/tested; mkdir -p "$KEEP"
# LOGS=FOLDER: of a suite that fails, all that its games wrote goes there as one NAME.tgz. Else only the last lines are shown and the rest is gone.
# A suite that has passed on this machine with the same files is not run again. FORCE=1 runs it all the same.
# name | what is broken if it fails, the name of the check in CI | cores it keeps busy | on how many machines CI shares it out | what is run | the files it depends on
# CI runs a suite only if one of those files has changed, or its own script, and then nothing is merged that fails. So list what it plays with, not all that it loads: what is too wide runs
# for nothing, what is too narrow lets a fault through. Those with "all" measure time and have the machine to themselves. The longest first, so that none is left alone at the end.
RULES='scripts/data.gd scripts/data scripts/sim native/src native/Cargo.toml native/Cargo.lock'
HEART='scripts/data.gd scripts/data scripts/net.gd scripts/wire.gd scripts/sim/sim.gd scripts/sim/core scripts/client/main.gd scripts/client/world.gd scripts/client/player.gd scripts/client/player project.godot native/Cargo.toml native/Cargo.lock native/src/lib.rs'
FIGHT='scripts/data.gd scripts/data scripts/sim/sim.gd scripts/sim/core scripts/sim/forts.gd scripts/sim/keeps.gd scripts/sim/parts/raids.gd scripts/sim/parts/strongholds.gd scripts/sim/parts/arms.gd scripts/sim/parts/captains.gd scripts/sim/parts/captains scripts/sim/parts/damage.gd scripts/sim/parts/watchmen.gd scripts/sim/parts/servants.gd scripts/sim/parts/duel.gd native/src/foes.rs native/src/fort.rs native/src/captain.rs native/src/captain native/src/arms.rs native/src/imbue.rs native/src/strokes.rs native/src/tempo.rs'
BOT='tests/client_bot.gd staging/stage.gd'
LONG=1500; [ -z "${CORE:-}" ] || LONG=560   # seconds. Many side by side take longer than the ten minutes that each has in CI, where it is alone
SUITES="frames|No hitches|all|1|LIMIT_MS=30 LIMIT_AVG=12 tests/frames.sh|scripts/tiers.gd native/src shaders scripts/client/world.gd scripts/client/ents.gd scripts/client/player.gd scripts/client/player scripts/client/figures.gd scripts/client/terrain_view.gd scripts/client/garden.gd scripts/client/crowns.gd scripts/client/drift.gd scripts/client/solid.gd scripts/client/fx.gd scripts/client/mats.gd scripts/client/warm.gd scripts/client/features/tablets.gd scripts/client/features/trowel.gd scripts/client/features/village.gd scripts/client/features/land.gd scripts/client/features/beasts.gd scripts/client/features/plagues.gd staging
feel|Quick to answer on a bad line|all|1|tests/feel.sh|$BOT scripts/net.gd scripts/wire.gd scripts/client/guess.gd scripts/client/ents.gd scripts/client/player.gd scripts/client/player scripts/client/world.gd native/src/track.rs native/src/gait.rs tools/lag_proxy.py
leviathan|Giants|1|1|tests/leviathan.sh|$BOT scripts/net.gd scripts/sim/sim.gd scripts/sim/core scripts/sim/deck.gd scripts/sim/spice.gd scripts/sim/parts/village.gd scripts/sim/parts/recall.gd scripts/client/lifter.gd scripts/client/ents.gd scripts/client/cockpit.gd scripts/client/player.gd scripts/client/player native/src/ride.rs native/src/track.rs native/src/worm.rs native/src/spice.rs
crew|Two play together|2|2|SHARE=\${HALF:+\$HALF/2} tests/crew.sh|$HEART scripts/sim scripts/client/features scripts/client/ents.gd scripts/client/guess.gd scripts/client/hud.gd scripts/client/windows native/src tests/crew tests/crew_bot.gd tests/crew_pair.gd tests/crew_scene.gd tools/lag_proxy.py staging/stage.gd
play|The guide leads to the first serpent|1|1|LIMIT=$LONG tests/play.sh|$RULES $BOT scripts/client/player.gd scripts/client/player scripts/client/hud.gd scripts/client/windows scripts/client/hold.gd
client|What the player sees|2|2|PART=client LIMIT=$LONG tests/run.sh|scripts native shaders assets project.godot tests/*.gd tools/ci/pack.sh tools/ci/release.sh staging
unit|Rules|2|2|PART=unit LIMIT=$LONG tests/run.sh|scripts native assets/forts project.godot tests/*.gd tests/data staging
flood|Over into the next garden|1|1|tests/flood.sh|$BOT tests/flood.gd scripts/net.gd scripts/saves.gd scripts/sim/sim.gd scripts/sim/core scripts/sim/passing.gd scripts/sim/vote.gd scripts/sim/parts/votes.gd scripts/sim/parts/flood.gd scripts/sim/parts/fruit.gd scripts/client/ark.gd scripts/client/ark_page.gd scripts/client/crossing.gd scripts/client/rain.gd scripts/client/features/flood.gd scripts/client/features/votes.gd scripts/client/main.gd scripts/client/world.gd native/src/saves.rs tools/lag_proxy.py
rust|Rust core works|2|1|(cd native && cargo fmt --check && cargo test --locked)|native
net|Eight people in one world|1|1|tests/net.sh|scripts native project.godot $BOT tools/lag_proxy.py staging
online|Online worlds|2|2|JOBS=2 tests/online.sh|tests/online.py tests/online_bot.gd tests/site_double.gd tests/cloud_double.gd scripts/online.gd scripts/account.gd scripts/crossing_line.gd scripts/errand.gd scripts/cloud.gd scripts/ships.gd scripts/invite.gd scripts/net.gd scripts/saves.gd scripts/sim/passing.gd scripts/sim/parts/harbour.gd scripts/client/menu.gd scripts/client/main.gd scripts/client/world.gd
saves|No world is lost|1|1|tests/saves.sh|scripts/saves.gd scripts/net.gd scripts/sim/sim.gd scripts/sim/core scripts/sim/older.gd scripts/sim/part.gd scripts/sim/parts/flood.gd scripts/client/main.gd scripts/client/settings.gd native/src/saves.rs project.godot tests/saves_close.gd tests/saves_flood.gd tests/saves_look.gd staging/stage.gd
ui|Every window fits|1|1|tests/ui.sh|scripts/data.gd scripts/data scripts/look.gd scripts/news.gd scripts/wiki.gd scripts/client assets/fonts :!scripts/client/voice.gd :!scripts/client/discord.gd staging
pad|Playing with a controller|1|1|tests/pad.sh|tests/pad_bot.gd tests/keys_bot.gd scripts/client/pad.gd scripts/client/pad_view.gd scripts/client/keys.gd scripts/client/keys_page.gd scripts/client/ui.gd scripts/client/hud.gd scripts/client/windows scripts/client/menu.gd scripts/client/player.gd scripts/client/player scripts/client/builds.gd scripts/client/hold.gd scripts/client/settings.gd scripts/client/features staging/stage.gd
voice|Voices|1|1|tests/voice.sh|$BOT scripts/talk.gd scripts/net.gd scripts/client/voice.gd native/src/voice.rs native/src/tongue.rs native/src/mic.rs tools/lag_proxy.py
server|A server rests and goes on|1|1|tests/server.sh|scripts/net.gd scripts/saves.gd scripts/sim/sim.gd scripts/sim/core scripts/client/main.gd project.godot
opening|The first minutes|1|1|tests/opening.sh|scripts native project.godot $BOT
discord|Discord status|1|1|tests/discord.sh|$BOT tests/discord.py scripts/net.gd scripts/client/discord.gd native/src/discord.rs
raid|One alone against raids|2|1|tests/raid.sh|$FIGHT $BOT scripts/client/player.gd scripts/client/player scripts/client/figures.gd scripts/client/features/raids.gd scripts/client/features/arms.gd native/src/gait.rs
tow|Towing the lost harvester|1|1|tests/tow.sh|$BOT scripts/sim/sim.gd scripts/sim/core scripts/sim/terrain.gd scripts/client/player.gd scripts/client/player native/src/ride.rs native/src/terrain.rs
hostile|Strangers do no harm|2|1|tests/hostile.sh|scripts/data.gd scripts/data scripts/net.gd scripts/wire.gd scripts/talk.gd scripts/sim native/src native/Cargo.toml native/Cargo.lock tests/hostile.gd
password|A password keeps strangers out|1|1|tests/password.sh|scripts/net.gd scripts/client/main.gd scripts/client/menu.gd
defence|A base defends itself|1|1|tests/defence.sh|$FIGHT tests/defence.gd
title|From the menu into a game|1|1|tests/title.sh|VERSION scripts native project.godot tests/title_bot.gd
load|Scripts load|1|1|tools/check.sh game|scripts shaders tools/*.gd tests/*.gd tests/*.sh project.godot tools/check.sh tools/lint_*.py tests/data/published.json staging
words|Words, wiki and docs|1|1|tools/check.sh words|scripts docs *.md native/src shaders tests tools .github tools/wiki.sh tools/wiki.gd tools/lint_text.py tools/lint_wiki.py tools/lint_docs.py tools/check.sh staging
workflows|Workflows are sound|1|1|tools/ci/lint.sh|.github/workflows tools/ci/lint.sh
releases|Packing and publishing|1|1|tests/metal.sh && tests/number.sh|tools/ci VERSION
dye|The dye reads the right spot|1|1|tests/dye.sh|tests/dye.gd scripts/client/features/dye.gd scripts/client/features/dye_eye.gd scripts/client/ui.gd scripts/client/settings.gd"
# Whether a suite is about something that differs from BASE. All of them are without one, or after a change to how suites are run.
touched() { # BASE COMMAND PATHS
	local -a p; read -ra p <<< "$3 $(grep -oE 'tests/[a-z]+\.sh' <<< "$2" | xargs)"
	[ -z "$1" ] || ! git diff --quiet "$1" HEAD -- tests/all.sh tools/ci/import.sh tools/build_native.sh "${p[@]}"; }
# CORE=built takes the Rust core as it lies in native/bin.
# --mine: runs what CI will run for this branch. Before the pull request is opened. Commit first.
if [ "$1" = --mine ]; then
	[ -z "$(git status --porcelain)" ] || { echo "Commit first: CI only sees what is committed"; exit 1; }
	git fetch -q origin main; B=$(git merge-base origin/main HEAD); set --; while IFS='|' read -r n _ _ _ x w; do ! touched "$B" "$x" "$w" || set -- "$@" "$n"; done <<< "$SUITES"
	[ $# != 0 ] || { echo "Nothing here that a test is about"; exit; }; echo "This branch touches: $*"
fi
# --changed BASE: the same as a list for the matrix in .github/workflows/build.yml.
if [ "$1" = --changed ]; then
	O=; while IFS='|' read -r n t _ k x w; do
		touched "${2:-}" "$x" "$w" || continue
		for i in $(seq "$k"); do if [ "$k" = 1 ]; then O+=",{\"name\":\"$t\",\"run\":\"$n\",\"half\":\"\"}"; else O+=",{\"name\":\"$t ($i/$k)\",\"run\":\"$n\",\"half\":\"$i\"}"; fi; done
	done <<< "$SUITES"; echo "[${O#,}]"; exit
fi
# What git calls the files a suite looks at, all together. Nothing if one of them has been changed since the last commit.
files() { # COMMAND PATHS
	local -a w=() v; read -ra w <<< "${2:-. :!docs :!*.md :!.github :!media :!tools :!tests}"
	read -ra v <<< "tests/*.gd tests/*.py tests/crew tests/data tools/lag_proxy.py scripts/client/player.gd scripts/client/player $(grep -oE 'tests/[a-z]+\.sh' <<< "$1" | xargs)"
	[ -z "$(git status --porcelain -- "${w[@]}"; git status --porcelain -- "${v[@]}")" ] || return
	{ git ls-files -s -- "${w[@]}"; git ls-files -s -- "${v[@]}"; echo "$1"; "$GODOT" --version; } | git hash-object --stdin; }
D=$(mktemp -d); trap 'kill $(jobs -pr) 2> /dev/null; wait; rm -rf "$D"' EXIT; trap 'exit 130' INT TERM;
for n in "$@"; do grep -q "^$n|" <<< "$SUITES" || { echo "No suite $n. There are: $(cut -d '|' -f 1 <<< "$SUITES" | xargs)"; exit 1; }; done
free=$CORES; port=26000; R=0; BAD=; declare -A NEED; declare -A SEEN; todo=(); N=0
while IFS='|' read -r n _ c _ x w; do
	[ $# = 0 ] || [[ " $* " == *" $n "* ]] || continue
	[ $# != 1 ] || c=all   # alone it may have the whole machine
	N=$((N + 1)); SEEN[$n]=$(files "$x" "$w")
	if [ -z "${FORCE:-}" ] && [ -n "${SEEN[$n]}" ] && [ -f "$KEEP/$n-${SEEN[$n]}" ]; then printf '%-10s ok     as before\n' "$n"; else todo+=("$n|$c|$x|$w"); fi
done <<< "$SUITES"
[ ${#todo[@]} = 0 ] || { { [ -n "${CORE:-}" ] || tools/build_native.sh; } && tools/ci/import.sh; } > "$D/ready" 2>&1 || { tail -n 30 "$D/ready"; exit 1; }
# Its own folder for saves and settings, its own ports: so none sees another.
start() { local n=$1 c=$2 x=$3; echo "$x|$4" > "$D/$n.what"; mkdir -p "$D/$n.home" "$D/$n.tmp"; NEED[$n]=$c; free=$((free - c)); ( export XDG_DATA_HOME="$D/$n.home" TMPDIR="$D/$n.tmp" PORT=$port JOBS=$c; TIMEFORMAT='%R %U %S'; { time eval "$x" > "$D/$n.log" 2>&1; } 2> "$D/$n.time"; echo $? > "$D/$n.r_"; mv "$D/$n.r_" "$D/$n.r" ) & port=$((port + 200)); }
# Files over 4 MB are left out: worlds and recordings, no log is that long.
keep() { mkdir -p "$LOGS"; (cd "$D" && find "$1.log" "$1.tmp" "$1.home" -type f -size -4096k -print0 | tar czf - --null -T -) > "$LOGS/$1.tgz" || echo "The logs of $1 could not be kept"; }
while [ ${#todo[@]} != 0 ] || [ ${#NEED[@]} != 0 ]; do
	for i in "${!todo[@]}"; do IFS='|' read -r n c x w <<< "${todo[$i]}"; [ "$c" != all ] || c=$CORES; [ "$c" -le "$CORES" ] || c=$CORES; if [ "$c" -le $free ]; then start "$n" "$c" "$x" "$w"; unset "todo[$i]"; fi; done
	sleep 0.2
	for n in "${!NEED[@]}"; do [ -f "$D/$n.r" ] || continue; free=$((free + NEED[$n])); unset "NEED[$n]"; r=$(cat "$D/$n.r"); read -r a b c < "$D/$n.time"
		printf '%-10s %s %4.0f s, %4.0f s of work\n' "$n" "$([ "$r" = 0 ] && echo 'ok    ' || echo FAILED)" "$a" "$(awk "BEGIN{print $b + $c}")"; IFS='|' read -r x w < "$D/$n.what"
		if [ "$r" = 0 ]; then h=${SEEN[$n]}; [ -z "$h" ] || [ "$h" != "$(files "$x" "$w")" ] || touch "$KEEP/$n-$h"; continue; fi; { R=1; BAD+=" $n"; [ -z "${LOGS:-}" ] || keep "$n"; tail -n "${LINES_:-60}" "$D/$n.log" | sed 's/^/    /'; }; done
done
S="$N suites in $((SECONDS - T0)) s"
if [ $R = 0 ]; then echo "ALL OK, $S"; else echo "FAILED:$BAD, $S"; fi
exit $R
