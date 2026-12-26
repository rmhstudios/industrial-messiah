#!/usr/bin/env bash
# mac_start.sh GAME.zip : unpacks a Mac build on a Mac and runs it as a server until it listens
set -euo pipefail; Z=$(cd "$(dirname "$1")" && pwd)/$(basename "$1"); D=$(mktemp -d); cd "$D"; unzip -q "$Z"; A=$(ls -d ./*.app); X=$(find "$A/Contents/MacOS" -type f | head -1)
codesign --verify --deep --strict "$A"; codesign -dv "$X" 2>&1 | head -5; lipo -archs "$X"; grep -A1 GameMode "$A/Contents/Info.plist"
"$X" --headless --quit-after 600 -- --server x --mic x > log.txt 2>&1 & P=$!
for _ in $(seq 60); do grep -q 'SERVER listening' log.txt && break; sleep 1; done
for _ in $(seq 20); do grep -q 'MIC closed' log.txt && break; sleep 1; done   # opening the microphone must not bring the game down, whether there is one or not
cat log.txt; kill $P 2>/dev/null || true; grep -q 'SERVER listening' log.txt; grep -q 'MIC closed' log.txt; ! grep -q 'SCRIPT ERROR' log.txt
