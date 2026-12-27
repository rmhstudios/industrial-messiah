#!/usr/bin/env bash
# On a Mac, when the Mac build from Linux lacks shaders: builds it again here, where Godot can compile them, into build/macos/, and puts them
# into mac_shaders/ for the next builds. linux/ holds the Linux build, to see that none is missing now.
set -euo pipefail; cd "$(dirname "$0")/../.."; mkdir -p build/macos; O=build/macos/IndustrialMessiah.zip; T=$(mktemp -d)
tools/export.sh macOS "$O"; grep -q baking_shaders export.txt
python3 -I tools/ci/pck.py same "$O" linux/*.pck | tee bake.txt; grep -q ', 0 missing' bake.txt
unzip -q "$O" -d "$T"; codesign --verify --deep --strict "$T"/*.app
rm -rf mac_shaders; mkdir mac_shaders; touch mac_shaders/.gdignore; python3 -I tools/ci/pck.py take "$O" mac_shaders
