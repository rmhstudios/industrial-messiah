#!/usr/bin/env bash
# Three real games and a stand-in for the Discord app. A bot takes the host through every situation the status knows.
cd "$(dirname "$0")/.." || exit 1; G=${GODOT:-godot}; D=$(mktemp -d); P=${PORT:-24620}; export MESSIAH_DISCORD_ID=123456789012345678
bound() { if [ -r /proc/net/udp ]; then grep -qi ":$(printf %04x "$P") " /proc/net/udp /proc/net/udp6; else lsof -nP -iUDP:"$P" > /dev/null 2>&1; fi; }   # looked up and not tried out: a try would take the port away from the host
python3 tests/discord.py "$D/a" "$D/b" "$D/c" > "$D/out.txt" 2>&1 & T=$!
for _ in $(seq 50); do grep -q READY "$D/out.txt" && break; sleep 0.1; done
XDG_RUNTIME_DIR="$D/a" timeout -k 5 200 $G --headless --path . --max-fps 30 -- --nosave --host x --port "$P" --name Host --bot status > "$D/host.log" 2>&1 & A=$!
XDG_RUNTIME_DIR="$D/c" timeout -k 5 200 $G --headless --path . --max-fps 30 -- --name Idle > "$D/idle.log" 2>&1 & C=$!
(for _ in $(seq 300); do bound && break; sleep 0.2; done; XDG_RUNTIME_DIR="$D/b" exec timeout -k 5 180 $G --headless --path . --max-fps 30 -- --nosave --join "127.0.0.1:$P" --name Friend > "$D/friend.log" 2>&1) & B=$!
for _ in $(seq 1600); do grep -q 'crew of 2' "$D/out.txt" && break; sleep 0.1; done; kill $B 2>/dev/null   # the friend leaves once both sides have shown it, however slow the machine is
wait $A; H=$?; wait $T; R=$?; kill $C 2>/dev/null; wait $B $C 2>/dev/null; grep -v READY "$D/out.txt"; grep -E '  ok  |FAIL|BOT' "$D/host.log"; [ $H = 0 ] || R=1
if grep -hE 'SCRIPT ERROR|^ERROR' "$D"/*.log | grep -vE 'leaked|still in use' | sort | uniq -c | head -5 | grep .; then R=1; fi
[ $R = 0 ] && echo "DISCORD OK" && rm -rf "$D" || echo "logs: $D"; exit $R
