#!/usr/bin/env bash
# Balance gate: solo and groups of 2, 4 and 8 must land between 30 and 75 hours. Each once plain and once
# with fruit, where somebody eats at every rank, in the order of gifts that came out shortest of eight (docs/BALANCE.md). Extra args go to the simulator.
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; D=$(mktemp -d); trap 'rm -rf "$D"' EXIT; F=0; P=()
for c in "0" "1 players=2" "1 players=4" "1 players=8" "0 fruit=2" "1 players=2 fruit=2" "1 players=4 fruit=1" "1 players=8 fruit=4"; do timeout 100 "$G" --headless --path . -s tests/balance_sim.gd -- $c "$@" >"$D/${c//[ =]/}" 2>&1 & P+=($!); done
for p in "${P[@]}"; do wait "$p" || F=1; done; cat "$D"/* | grep -vE '^Godot|^$'; exit $F
