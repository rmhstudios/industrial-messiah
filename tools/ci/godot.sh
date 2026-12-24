#!/usr/bin/env bash
# Puts Godot on PATH for CI, on Linux or a Mac. usage: tools/ci/godot.sh VERSION [templates]
set -euo pipefail; V=$1; B=https://github.com/godotengine/godot/releases/download/$V-stable; D=$HOME/godot; mkdir -p "$D"; MAC=; if [ "$(uname)" = Darwin ]; then MAC=1; fi
if [ ! -e "$D/godot" ]; then
	N=linux.x86_64; if [ $MAC ]; then N=macos.universal; fi
	curl -fsSL --retry 5 -o "$D/g.zip" "$B/Godot_v$V-stable_$N.zip"; unzip -q "$D/g.zip" -d "$D"; rm "$D/g.zip"
	if [ $MAC ]; then ln -s "$D/Godot.app/Contents/MacOS/Godot" "$D/godot"; else mv "$D"/Godot_v* "$D/godot"; fi
fi
T=$HOME/.local/share/godot/export_templates/$V.stable; if [ $MAC ]; then T="$HOME/Library/Application Support/Godot/export_templates/$V.stable"; fi
if [ "${2:-}" = templates ] && [ ! -f "$T/version.txt" ]; then curl -fsSL --retry 5 -o "$D/t.tpz" "$B/Godot_v$V-stable_export_templates.tpz"; mkdir -p "$T"; unzip -q -j "$D/t.tpz" 'templates/version.txt' 'templates/linux_release.x86_64' 'templates/windows_release_x86_64.exe' 'templates/macos.zip' 'templates/icudt_godot.dat' -d "$T" || [ $? = 11 ]; rm "$D/t.tpz"; fi
echo "$D" >> "${GITHUB_PATH:-/dev/null}"
