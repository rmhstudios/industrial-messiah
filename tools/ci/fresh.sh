#!/usr/bin/env bash
# fresh.sh GAME [OUT] : starts a build the way a new player does, with nothing stored, and takes a picture of the title and one of a fight.
# Fails when the player's computer had to compile a shader of ours: that is a freeze with every core busy. See "Warm" in docs/PERFORMANCE.md.
set -uo pipefail; X=$(cd "$(dirname "$1")" && pwd)/$(basename "$1"); O=${2:-fresh}; mkdir -p "$O"; O=$(cd "$O" && pwd); R=0
OWN='c0a9bee3317f|60fbb158a5f4'   # two the engine always makes for itself, before the game begins
LINES_=$(command -v stdbuf > /dev/null && echo stdbuf -oL)   # so that a game that is stopped has said what it did
run() {   # NAME flags
	local n=$1 h="$O/$1"; shift; rm -rf "$h"; mkdir -p "$h"
	HOME=$h XDG_DATA_HOME=$h/d XDG_CONFIG_HOME=$h/c XDG_CACHE_HOME=$h/k perl -e 'alarm shift; exec @ARGV' "${LIMIT:-200}" $LINES_ "$X" --rendering-method forward_plus --audio-driver Dummy --resolution "${SIZE:-320x180}" -- --preset "${PRESET:-1}" --watch 4 --out "$O/$n.png" "$@" > "$O/$n.log" 2>&1 || echo "$n ended with $?"
	grep -E '^WATCH|SCRIPT ERROR|SHADER ERROR' "$O/$n.log" | tail -4; local late; late=$(find "$h" -name '*.cache' -path '*shader_cache*' | grep -vE "$OWN")
	echo "FRESH $n: $(printf '%s' "$late" | grep -c .) shaders left for the player"; [ -z "$late" ] || { printf '%s\n' "$late" | sed 's#.*shader_cache/##'; R=1; }
	ls "$O/$n"*.png > /dev/null || { tail -20 "$O/$n.log"; R=1; }
	return $R
}
run title --menushot title --at 2 & run fight --shot fight --frames 6 & W=($(jobs -p)); for p in "${W[@]}"; do wait "$p" || R=1; done
[ -z "$(grep -lE 'SCRIPT ERROR|SHADER ERROR' "$O"/*.log)" ] || R=1
exit $R
