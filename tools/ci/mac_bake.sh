#!/usr/bin/env bash
# On a Mac: if the Mac build in dist/ lacks shaders the Linux build in linux/ has, builds it again here, where Godot can compile them, into
# build/macos/, and puts them into mac_shaders/ for the next builds. The job then hands that build on in place of the one from Linux.
set -euo pipefail; cd "$(dirname "$0")/../.."; P=$(ls linux/*.pck); python3 -I tools/ci/pck.py same dist/IndustrialMessiah.zip "$P" | tee bake.txt
if grep -q ', 0 missing' bake.txt; then exit 0; fi
mkdir -p build/macos; O=build/macos/IndustrialMessiah.zip
tools/export.sh macOS "$O"
grep -q baking_shaders export.txt; python3 -I tools/ci/pck.py same "$O" "$P"; tools/ci/mac_start.sh "$O"
rm -rf mac_shaders; mkdir mac_shaders; touch mac_shaders/.gdignore; python3 -I tools/ci/pck.py take "$O" mac_shaders
