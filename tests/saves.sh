#!/usr/bin/env bash
# Mistreats a real dedicated server: killed while writing, stopped politely, given no disk space. No world may be lost.
# shellcheck disable=SC2319  # here $? after a test is what is meant: say reports whether it held
cd "$(dirname "$0")/.." || exit 1; G=${GODOT:-godot}; D=$(mktemp -d); S=; trap '[ -n "$S" ] && kill -9 $S 2>/dev/null' EXIT; export XDG_DATA_HOME="$D/data" HOME="$D"; F=0; P=${PORT:-24690}
say() { if [ "$1" = 0 ]; then echo "  ok   $2"; else echo "  FAIL $2"; F=1; fi; }
up() { rm -f "$D/log"; : > "$D/log"; ( [ -z "$LIMIT" ] || ulimit -f "$LIMIT"; exec "$G" --headless --path . --max-fps 60 -- --server x --port "$P" --name Rough "$@" ) > >(cat >> "$D/log") 2>&1 & S=$!; for _ in $(seq 400); do grep -q "SERVER listening" "$D/log" && return 0; sleep 0.1; done; return 1; }
seed() { grep -o 'seed [0-9]*' "$D/log"; }; look() { "$G" --headless --path . -s tests/saves_look.gd 2>/dev/null | grep '^LOOK'; }

up --rich x || { cat "$D/log"; echo "SAVES FAILED: no start"; exit 1; }; A=$(seed); kill -TERM $S; wait $S; say $? "ends by itself when told to"
up; [ "$A" = "$(seed)" ] && [ -n "$A" ]; say $? "goes on with the same world when started again"; look > /dev/null
timeout -k 5 90 "$G" --headless --path . -- --server x --port $((P + 1)) --name Rough > "$D/log2" 2>&1; grep -q "already running" "$D/log2"; say $? "a second server keeps its hands off"
kill -9 $S; wait $S 2>/dev/null

bad() { BAD=1; echo "       try $i: $1"; }
BAD=0; for i in $(seq 12); do up --savestorm x || bad "did not start"; sleep "0.$((RANDOM % 70 + 10))"; kill -9 $S; wait $S 2>/dev/null; O=$(grep -E '(WARN|ERROR) SAVE ' "$D/log") && bad "$O"; [ "$A" = "$(seed)" ] || bad "another world: $(seed), not $A"; done
say $BAD "killed 12 times while writing, last save always good"; look

B=$(look | cut -d' ' -f3); trap '' XFSZ; LIMIT=1 up --savestorm x; sleep 1; kill -9 $S; wait $S 2>/dev/null; cp "$D/log" "$D/full"; trap - XFSZ
grep -q "ERROR SAVE could not save" "$D/full"; say $? "says so when the disk is full"; L=$(look); [ -n "$B" ] && [ "$(echo "$L" | cut -d' ' -f2)" = good ]; say $? "and the save from before is untouched"
rain() { ( [ -z "$LIMIT" ] || ulimit -f "$LIMIT"; exec "$G" --headless --path . -s tests/saves_flood.gd 2>&1 ) | tee "$D/log_rain" | grep '^RAIN'; }
# shellcheck disable=SC2010  # counts files the test made itself, their names are known
kept() { (cd "$D"/data/godot/app_userdata/*/saves && ls | grep -c 'before the flood'); }
trap '' XFSZ; R=$(LIMIT=1 rain); trap - XFSZ; [[ $R == "RAIN 0 The old garden could not be kept"* ]] && [ "$(kept)" = 0 ] && [ "$(look)" = "$L" ]; say $? "no rain falls while the disk is full, and the save is untouched"
R=$(rain); [[ $R == "RAIN 1 "* ]] && [ "$(kept)" = 1 ] && [ "$(look)" = "$L" ]; say $? "it falls once the old garden is kept under a name of its own"; rain > /dev/null; [ "$(kept)" = 2 ]; say $? "and a second one beside the first"
T=$(timeout -k 5 60 "$G" --headless --path . -s tests/saves_close.gd 2>&1 | grep '^CLOSE'); [[ $T == *"stays, Could not save"*"then ends"* ]] && [[ $T == *"saved and ends"* ]]; say $? "a closed window waits once when the world cannot be saved"; echo "$T" | sed "s/^/       /"
U=$(echo "$D"/data/godot/app_userdata/*); printf '[options]\nmaster=0.5\n[me]\nname="Ada"\n' > "$U/settings.cfg.bak"; printf '[opti\0\0' > "$U/settings.cfg"; O=$("$G" --headless --path . -s tests/saves_look.gd 2>&1); grep -q "^LOOK.*name Ada" <<< "$O"; say $? "damaged settings come back from their copy"; grep -q "ERROR DISK Your settings were damaged" <<< "$O"; say $? "and the log says so"
rm -f "$D"/data/godot/app_userdata/*/saves/*.sav; up; grep -q 'SAVE .*missing' "$D/log" && [ "$A" = "$(seed)" ]; say $? "file deleted: continues from a copy"; kill -TERM $S; wait $S
grep -h 'SCRIPT ERROR' "$D"/log* && F=1
[ $F = 0 ] && { rm -rf "$D"; echo "SAVES OK"; } || echo "SAVES FAILED, see $D"; exit $F
