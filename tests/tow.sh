#!/usr/bin/env bash
# The lost harvester near the landing: a bot drives out, hooks it on and tows it home, on several worlds at once. Seeds as arguments. Time is counted in pictures, so the limit on the wall only stops one that hangs.
cd "$(dirname "$0")/.." || exit 1; R=0; P=(); D=$(mktemp -d); [ $# = 0 ] && set -- 1 5 16
for s in "$@"; do (timeout 300 ${GODOT:-godot} --headless --fixed-fps 20 --path . -- --bot tow --seed "$s" > "$D/$s" 2>&1) & P+=($!); done
for p in "${P[@]}"; do wait "$p" || R=1; done
for s in "$@"; do grep -E '  ok  |FAIL|there and|SCRIPT ERROR|at: .*res://' "$D/$s" | sed "s/^/world $s /"; grep -q 'SCRIPT ERROR' "$D/$s" && R=1; done
[ $R = 0 ] && rm -rf "$D" && echo "TOW OK" || echo "TOW FAILED, logs: $D"; exit $R
