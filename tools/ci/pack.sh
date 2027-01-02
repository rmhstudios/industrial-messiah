#!/usr/bin/env bash
# Packs the exported builds in dist/ into the files that people and the updater load, in pack/. release.sh puts them on the Releases page as they are.
set -euo pipefail
cd "$(dirname "$0")/../.."; rm -rf pack; mkdir pack; O=$PWD/pack
(cd dist/IndustrialMessiah-windows && zip -qr "$O/windows.zip" .)
(cd dist/IndustrialMessiah-linux && chmod +x IndustrialMessiah.x86_64 && tar czf "$O/linux.tar.gz" . && tar cf "$O/linux.tar" .)
python3 -I tools/ci/parts.py store dist/IndustrialMessiah-macos/IndustrialMessiah.zip "$O/macos.zip"; tools/ci/dmg.sh "$O/macos.zip" "$O/mac.dmg"
python3 -I tools/ci/pck.py one dist/IndustrialMessiah-windows/IndustrialMessiah.exe "$O/windows.exe"
# What each is made of: a game loads only the pieces that it lacks, see scripts/pieces.gd. Inside a .gz nothing can be found again
python3 -I tools/ci/parts.py list "$O/windows.exe" "$O/macos.zip" "$O/linux.tar"
