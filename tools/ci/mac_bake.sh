#!/usr/bin/env bash
# On a Mac, when the Mac build from Linux lacks shaders: builds it again here, where Godot can compile them, into build/macos/, and puts them
# into mac_shaders/ for the next builds. linux/ holds the Linux build, to see that none is missing now. What the last build compiled is used again.
set -euo pipefail; cd "$(dirname "$0")/../.."; mkdir -p build/macos; O=build/macos/IndustrialMessiah.zip; T=$(mktemp -d); export METAL_KEPT=$T/kept METAL_XCRUN=$PWD/tools/ci/metal/xcrun; mkdir "$METAL_KEPT"
known() { python3 -I tools/ci/pck.py keep "$1" "$METAL_KEPT"; }   # pieces are filed by their source, so those of several builds go together
tools/ci/mac_shaders.sh | tee "$T/from"; known mac_shaders || echo "::warning::Nothing to use again there"
if grep -q "earlier run" "$T/from"; then tools/ci/mac_shaders.sh "$T/newest" && known "$T/newest" || true; fi   # main has moved on since
rm -rf mac_shaders; G=$(command -v "${GODOT:-godot}"); clang -dynamiclib -O1 -Wall -o "$T/turn.dylib" tools/ci/metal/turn.c
printf '#!/bin/bash\nDYLD_INSERT_LIBRARIES="%s" exec "%s" "$@"\n' "$T/turn.dylib" "$G" > "$T/godot"; chmod +x "$T/godot"   # set here, macOS takes it away from every shell on the way
export GODOT_MTL_SHADER_LOAD_STRATEGY=lazy   # Godot compiles for its own window only what it draws there, not its whole renderer
GODOT=$T/godot tools/export.sh macOS "$O"; grep -q baking_shaders export.txt
n() { cat "$METAL_KEPT/$1" 2> /dev/null | wc -l | tr -d ' '; }; echo "Shader pieces: $(n new) compiled, $(n again) used again, $(n other) with flags tools/ci/metal/xcrun does not know, $(n together) while another was at work"; sort -u "$METAL_KEPT/other" 2> /dev/null || true
[ "$(n together)" = 0 ] || echo "::warning::More than one thread packs shaders, see addons/mac_shaders"
[ "$(n new)$(n again)" != 00 ] || echo "::warning::tools/ci/metal was not asked, every shader was compiled"
python3 -I tools/ci/pck.py same "$O" linux/*.pck | tee bake.txt; grep -q ', 0 missing' bake.txt
unzip -q "$O" -d "$T"; codesign --verify --deep --strict "$T"/*.app
mkdir mac_shaders; touch mac_shaders/.gdignore; python3 -I tools/ci/pck.py take "$O" mac_shaders; python3 -I tools/ci/pck.py keep mac_shaders "$T/made" "$METAL_KEPT" && exit   # red if one was packed as source only: players would compile it. Or with a library not made of it
tools/ci/metal/xcrun why "$T"/made/bad/*.metal; exit 1
