#!/usr/bin/env bash
# Ray tracing on a Mac: compiles the shader both ways, then traces the start of the game and compares with what is on screen.
# GitHub's Macs are virtual and cannot trace, so the picture uses our own box tree. On a real Mac, SOFT= uses Apple's tracer.
set -euo pipefail; cd "$(dirname "$0")/../.."; O=${1:-rays}; mkdir -p "$O"; SOFT=${SOFT-1}; if [ -n "$SOFT" ]; then export MAC_RAYS_SOFT=1 RT_DEBUG=1; fi
swiftc tools/ci/rays.swift -o "$O/rays" && "$O/rays" native/src/mac_rays.metal
shot() {   # NAME LEVEL [RAYS]
	perl -e 'alarm shift; exec @ARGV' "${LIMIT:-240}" "${GODOT:-godot}" --path . --rendering-method forward_plus --audio-driver Dummy --resolution 640x360 --fixed-fps 30 -- --shot hub --out "$O/$1.png" --preset 3 --set-scale 1.0 --set-upscaler 0 --set-aa 0 --set-fog false --set-rays "${3:-1}" --set-rt "$2" > "$O/$1.log" 2>&1 || echo "$1 ended with $?"
	grep -E "SHOT|ERROR|Metal|Rays:|chip ms" "$O/$1.log" | sort | uniq -c | head -20 || tail -n 25 "$O/$1.log"; [ -f "$O/$1.png" ]; ! grep -q "Metal rays:" "$O/$1.log"
}
shot depth 8; "${GODOT:-godot}" --headless --path . -s tools/ci/rays.gd -- "$O/depth.png" | grep RAYS
shot off 0; shot full 3; shot half 3 0
for x in full half; do "${GODOT:-godot}" --headless --path . -s tools/ci/rays.gd -- "$O/$x.png" "$O/off.png" | grep RAYS; done
