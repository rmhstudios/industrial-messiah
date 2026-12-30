#!/usr/bin/env bash
# Finds hitches on the processor side: flies over a planet-sized factory and prints the slowest frames and what they did.
# --lay: a tablet of 1024 pieces hangs, moves, is laid and taken back on the way. It fails when not all of it was. --hole: a stream in its hall, so that much of it cannot stand. --mirror x: it is mirrored on the way, and back.
# --land: groves on every free place near home, and as many thorns as can be shown.
# --deck: a Behemoth on its way with as much on its deck as it bears and seven people walking about there.
# --plague KIND: frogs, locusts, darkness or blood come after four seconds.
# --herd: as many beasts as there can be, all within hearing, and a flight in circles above them.
# --flood x: the garden is finished and the water rises over it, or --flood 320 for that second of the rain.
# Usage: tests/frames.sh [more flags, e.g. --preset 4 --seconds 20]. LIMIT_MS fails the run above that 99.9 % frame time.
cd "$(dirname "$0")/.."; O=$(timeout 170 "${GODOT:-godot}" --headless --path . --fixed-fps 60 -- --shot frames --preset 3 "$@" 2>&1); echo "$O" | grep -vE '^Godot|^$|Initialize'
T=$(echo "$O" | awk '$1=="FRAME"{print $4}'); [ -n "$T" ] || { echo "FRAMES FAILED: no report"; exit 1; }
if [[ " $* " == *" --lay "* ]] && [ "$(echo "$O" | grep -cE "^LAID (all|and all taken back)")" != 2 ]; then echo "FRAMES FAILED: the tablet was not laid as it should be"; exit 1; fi
if awk "BEGIN{exit !($T > ${LIMIT_MS:-1e9})}"; then echo "FRAMES FAILED: $T ms, limit $LIMIT_MS ms"; exit 1; fi; echo "FRAMES OK"
