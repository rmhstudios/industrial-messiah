#!/usr/bin/env bash
# Puts Godot on PATH for CI, on Linux or a Mac. usage: tools/ci/godot.sh VERSION [templates]
set -euo pipefail; V=$1; B=https://github.com/godotengine/godot/releases/download/$V-stable; D=$HOME/godot; mkdir -p "$D"; MAC=; if [ "$(uname)" = Darwin ]; then MAC=1; fi
H=$(cd "$(dirname "$0")" && pwd)/godot.sha512   # a new version needs its rows there, from SHA512-SUMS.txt on its release page
load() {   # NAME FILE: nothing is unpacked that is not the very file we know
	local sum; sum=$(grep "  $1\$" "$H" | cut -d' ' -f1 || true); [ "$sum" ] || { echo "$1 has no row in tools/ci/godot.sha512"; exit 1; }
	curl -fsSL --retry 5 -o "$2" "$B/$1"; local got; got=$(openssl dgst -sha512 < "$2"); [ "${got##* }" = "$sum" ] || { echo "$1 is not the file it should be"; rm -f "$2"; exit 1; }
}
if [ ! -e "$D/godot" ]; then
	N=linux.x86_64; if [ $MAC ]; then N=macos.arm64; fi
	load "Godot_v$V-stable_$N.zip" "$D/g.zip"; unzip -q "$D/g.zip" -d "$D"; rm "$D/g.zip"
	if [ $MAC ]; then ln -s "$D/Godot.app/Contents/MacOS/Godot" "$D/godot"; else mv "$D"/Godot_v* "$D/godot"; fi
fi
T=$HOME/.local/share/godot/export_templates/$V.stable; if [ $MAC ]; then T="$HOME/Library/Application Support/Godot/export_templates/$V.stable"; fi
if [ "${2:-}" = templates ] && [ ! -f "$T/linux_debug.x86_64" ]; then load "Godot_v$V-stable_export_templates.tpz" "$D/t.tpz"; mkdir -p "$T"; unzip -q -j "$D/t.tpz" 'templates/version.txt' 'templates/linux_release.x86_64' 'templates/linux_debug.x86_64' 'templates/windows_release_x86_64.exe' 'templates/windows_debug_x86_64.exe' 'templates/macos.zip' 'templates/icudt_godot.dat' -d "$T" || [ $? = 11 ]; rm "$D/t.tpz"; fi
echo "$D" >> "${GITHUB_PATH:-/dev/null}"
