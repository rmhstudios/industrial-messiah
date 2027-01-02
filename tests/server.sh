#!/usr/bin/env bash
# An always-on server: it rests while nobody is on it, goes on where it stopped when someone comes back, keeps its world over a restart. --awake x never rests.
cd "$(dirname "$0")/.." || exit 1; G=${GODOT:-godot}; P=${PORT:-24610}; D=$(mktemp -d); export XDG_DATA_HOME="$D/data"; R=0
serve() { $G --headless --path . --max-fps 60 -- --server x --port $P --name Rest "$@" > "$D/$L" 2>&1 & SRV=$!; for _ in $(seq 80); do grep -q "SERVER listening" "$D/$L" && return; sleep 0.25; done; }
visit() { $G --headless --path . --max-fps 30 -- --nosave --join 127.0.0.1:$P --name Guest > "$D/guest.log" 2>&1 & local c=$!; for _ in $(seq 60); do [ "$(grep -c "SERVER goes on" "$D/$L")" -ge "$1" ] && break; sleep 0.25; done; sleep 4; kill $c; wait $c 2>/dev/null; for _ in $(seq 160); do [ "$(grep -c "SERVER rests" "$D/$L")" -gt "$1" ] && break; sleep 0.25; done; }
at() { grep "SERVER $1" "$D/$L" | sed -n "$2p" | grep -oE "[0-9.]+ s" | cut -d' ' -f1; }
check() { if awk "BEGIN{exit !($2)}"; then echo "  ok   $1"; else echo "  FAIL $1 ($2)"; R=1; fi; }
L=1.log; serve; visit 1; sleep 3; visit 2; A=$(at rests 2); B=$(at "goes on" 2); C=$(at rests 3)
for _ in $(seq 40); do grep -qF "SERVER saved, at $C s" "$D/$L" && break; sleep 0.25; done   # the save is written on a thread of its own, after the word that it rests
check "nobody ever came: time stands at 0" "$(at rests 1 | grep -q . && at rests 1 || echo 9) == 0"; check "a visit moves it on" "${A:-0} > 2"; check "it waits for the next one" "${B:--1} == ${A:--2}"; check "and goes on" "${C:-0} > ${B:-9}"
check "the log says who came and went" "$(grep -cE '^[0-9:]{8} SERVER Guest (joined, 1|left, 0) here$' "$D/$L") == 4"; check "and that it was saved" "$(grep -cE "SERVER saved, at $C" "$D/$L") > 0"; check "but not from where" "$(grep SERVER "$D/$L" | grep -c 127.0) == 0"
kill $SRV; wait $SRV 2>/dev/null; L=2.log; serve; sleep 1; check "a restart keeps the world" "$(at rests 1 | grep . || echo -1) >= ${C:-9} - 0.2"; kill $SRV; wait $SRV 2>/dev/null
L=3.log; serve --awake x; sleep 2; check "--awake never rests" "$(grep -c rests "$D/$L") == 0"; kill $SRV; wait $SRV 2>/dev/null
grep -hE "SCRIPT ERROR|handle_crash" "$D"/*.log && R=1; [ $R = 0 ] && { echo "SERVER OK"; rm -rf "$D"; } || echo "SERVER FAILED, logs: $D"; exit $R
