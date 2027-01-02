#!/usr/bin/env bash
# Voices between five games on a bad line (LAG, JITTER, LOSS as in net.sh): one speaks, plainly and in the tongue of angels, near and far. Two listen, one has voices off, one floods the host with packets.
cd "$(dirname "$0")/.." || exit 1; P=${PORT:-24690}; G=${GODOT:-godot}; D=$(mktemp -d); PIDS=()
bound() { if [ -r /proc/net/udp ]; then grep -qi ":$(printf %04x "$P") " /proc/net/udp /proc/net/udp6; else lsof -nP -iUDP:"$P" > /dev/null 2>&1; fi; }   # looked up and not tried out: a try would take the port away from the host
python3 tools/lag_proxy.py $((P + 1)) $P "${LAG:-75}" "${JITTER:-30}" "${LOSS:-2}" > "$D/proxy.txt" & PRX=$!
run() { timeout -k 5 240 $G --headless --path . --max-fps 60 -- --name "$1" --bot voice "${@:2}" > "$D/$1.log" 2>&1 & PIDS+=($!); }
run Ear --set-voice 1 --host x --port $P; for _ in $(seq 300); do bound && break; sleep 0.2; done   # nobody knocks before it stands, however slow the machine is
for n in Far Flood Mouth; do run $n --set-voice 1 --join 127.0.0.1:$((P + 1)); done; run Deaf --set-voice 0 --join 127.0.0.1:$((P + 1))
R=0; for p in "${PIDS[@]}"; do wait "$p" || R=1; done; kill $PRX; wait $PRX 2>/dev/null
for n in Ear Far Flood Mouth Deaf; do echo "== $n"; grep -A30 '^BOT' "$D/$n.log" | grep -v leaked | grep -E '^BOT|^  ' || { echo "no report"; R=1; }; E=$(grep -E 'SCRIPT ERROR|handle_crash|panicked' "$D/$n.log" | sort | uniq -c); [ -z "$E" ] || { echo "$E"; R=1; }; done
[ $R = 0 ] && { rm -rf "$D"; echo "VOICE OK"; } || echo "VOICE FAILED, logs: $D"; exit $R
