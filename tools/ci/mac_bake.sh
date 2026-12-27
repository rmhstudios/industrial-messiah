#!/usr/bin/env bash
# On a Mac, when the Mac build from Linux lacks shaders: builds it again here, where Godot can compile them, into build/macos/, and puts them
# into mac_shaders/ for the next builds. linux/ holds the Linux build, to see that none is missing now. What the last build compiled is used again.
set -euo pipefail; cd "$(dirname "$0")/../.."; mkdir -p build/macos; O=build/macos/IndustrialMessiah.zip; T=$(mktemp -d); export METAL_KEPT=$T/kept; mkdir "$METAL_KEPT"
tools/ci/mac_shaders.sh && python3 -I tools/ci/pck.py keep mac_shaders "$METAL_KEPT" || echo "::warning::Nothing to use again, every shader is compiled"
rm -rf mac_shaders; C=~/Library/Developer/Toolchains/kept.xctoolchain; mkdir -p $C/usr/bin; for t in metal metal-dsymutil; do cp tools/ci/metal/metal $C/usr/bin/$t; done
plutil -create xml1 $C/Info.plist; plutil -insert CFBundleIdentifier -string messiah.kept $C/Info.plist; export TOOLCHAINS=messiah.kept
xcrun -sdk macosx -f metal | grep -q kept.xctoolchain || { echo "::warning::This Xcode does not take our stand-in for metal"; unset TOOLCHAINS; }
tools/export.sh macOS "$O"; grep -q baking_shaders export.txt
n() { cat "$METAL_KEPT/$1" 2> /dev/null | wc -l | tr -d ' '; }; echo "Shader pieces: $(n new) compiled, $(n again) used again, $(n other) with flags tools/ci/metal/metal does not know"; sort -u "$METAL_KEPT/other" 2> /dev/null || true
python3 -I tools/ci/pck.py same "$O" linux/*.pck | tee bake.txt; grep -q ', 0 missing' bake.txt
unzip -q "$O" -d "$T"; codesign --verify --deep --strict "$T"/*.app
mkdir mac_shaders; touch mac_shaders/.gdignore; python3 -I tools/ci/pck.py take "$O" mac_shaders
