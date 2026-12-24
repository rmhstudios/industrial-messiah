#!/usr/bin/env bash
# Two real games and a stand-in for the Discord app: status, invitation, joining, asking to join.
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; D=$(mktemp -d); P=${PORT:-24620}; export MESSIAH_DISCORD_ID=123456789012345678
python3 tests/discord.py "$D/a" "$D/b" > "$D/out.txt" 2>&1 & T=$!
for i in $(seq 50); do grep -q READY "$D/out.txt" && break; sleep 0.1; done
XDG_RUNTIME_DIR="$D/a" timeout 100 $G --headless --path . --max-fps 30 -- --nosave --host x --port "$P" --name Host --bot greet > "$D/host.log" 2>&1 & A=$!
XDG_RUNTIME_DIR="$D/b" timeout 100 $G --headless --path . --max-fps 30 -- --name Friend > "$D/friend.log" 2>&1 & B=$!
wait $T; R=$?; kill $A $B 2>/dev/null; wait $A $B 2>/dev/null; grep -v READY "$D/out.txt"
if grep -hE 'SCRIPT ERROR|^ERROR' "$D"/*.log | grep -vE 'leaked|still in use' | sort | uniq -c | head -5 | grep .; then R=1; fi
[ $R = 0 ] && rm -rf "$D" || echo "logs: $D"; exit $R
