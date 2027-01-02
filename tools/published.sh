#!/usr/bin/env bash
# After a release: writes tests/data/published.json from its tag and makes tests/data/worlds/VERSION.sav with the release itself. Commit both, in a pull
# request of their own. Usage: tools/published.sh VERSION [BUILD]. BUILD: the folder of the unpacked Linux release, else it is fetched with gh.
set -eu
V=${1:?usage: tools/published.sh VERSION [BUILD]}; V=${V#v}; B=${2:-}; [ -z "$B" ] || B=$(cd "$B" && pwd)
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; T=$(mktemp -d); P=; trap '[ -z "$P" ] || kill $P 2>/dev/null || true; rm -rf "$T"' EXIT
git rev-parse -q --verify "refs/tags/v$V" >/dev/null || git fetch -q --depth 1 origin tag "v$V"
# Data of that release as one script: data.gd and every script that it extends, what is lowest first
F=scripts/data.gd; : > "$T/chain"
while [ -n "$F" ]; do git show "v$V:$F" > "$T/part"; F=$(sed -n 's|^extends "res://\(.*\)"$|\1|p' "$T/part"); { grep -vE '^(class_name|extends) ' "$T/part"; cat "$T/chain"; } > "$T/data.gd"; cp "$T/data.gd" "$T/chain"; done
git show "v$V:scripts/sim/sim.gd" > "$T/sim.gd"
mkdir "$T/build" "$T/data" "$T/home"
if [ -n "$B" ]; then cp -a "$B/." "$T/build/"   # a copy: an old build may update itself where it lies
else gh release download "v$V" -p "IndustrialMessiah-v$V-linux.tar.gz" -D "$T" && tar xzf "$T/IndustrialMessiah-v$V-linux.tar.gz" -C "$T/build"; fi
X=$(find "$T/build" -name IndustrialMessiah.x86_64 | head -1); [ -n "$X" ] || { echo "No IndustrialMessiah.x86_64 in the build"; exit 1; }; chmod +x "$X"
echo "Running $V for a moment, to make its world"
(cd "$(dirname "$X")" && XDG_DATA_HOME="$T/data" HOME="$T/home" exec "$X" --headless --max-fps 60 -- --server x --port $((20000 + RANDOM % 20000)) --name Old --update off --full x --rich x) > "$T/log" 2>&1 & P=$!
sleep 14; kill -TERM $P 2>/dev/null || true; for _ in $(seq 100); do kill -0 $P 2>/dev/null || break; sleep 0.2; done; kill -KILL $P 2>/dev/null || true; wait $P 2>/dev/null || true; P=
S=$(find "$T/data" "$T/home" -path '*/saves/Old.sav' | head -1); [ -n "$S" ] || { echo "It saved no world:"; tail -20 "$T/log"; exit 1; }
"$G" --headless --path . -s tools/published.gd -- "$V" "$T/data.gd" "$T/sim.gd" "$S"
