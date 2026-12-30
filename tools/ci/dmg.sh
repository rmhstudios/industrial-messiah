#!/usr/bin/env bash
# dmg.sh ZIP OUT.dmg : the Mac app as one file, on Linux. It opens with a double click and shows the app beside the folder it is pulled into: an app is a folder itself,
# and no download can be that. Needs xorriso. `dmg.sh --try DMG`, on a Mac, opens it and starts the app from it once, as the updater tries a new version.
set -euo pipefail; T=$(mktemp -d); M=$T/mount; HERE=$(cd "$(dirname "$0")" && pwd)
if [ "$1" = --try ]; then
	trap 'hdiutil detach -quiet -force "$M" 2> /dev/null || true; rm -rf "$T"' EXIT; mkdir "$M"
	hdiutil verify "$2"; hdiutil attach -nobrowse -readonly -mountpoint "$M" "$2"; ls -la "$M"; [ "$(readlink "$M/Applications")" = /Applications ]
	cp -R "$M"/*.app "$T/"; for a in "$M"/*.app "$T"/*.app; do codesign --verify --deep --strict "$a"; done   # there, and where a player pulls it to
	for a in "$M"/*.app "$T"/*.app; do
		rm -f "$T/trial"; X=("$a"/Contents/MacOS/*); perl -e 'alarm 120; exec @ARGV' "${X[0]}" --headless -- --trial "$T/trial" > "$T/log" 2>&1 || true
		[ -s "$T/trial" ] || { tail -n 30 "$T/log"; echo "The app does not start"; exit 1; }; echo "Starts: $(head -c 200 "$T/trial")"
	done
	exit
fi
trap 'rm -rf "$T"' EXIT; mkdir -p "$T/in" "$(dirname "$2")"; unzip -q "$1" -d "$T/in"; ls -d "$T"/in/*.app > /dev/null; ln -s /Applications "$T/in/Applications"
chmod -R u+rwX,go+rX,go-w "$T/in/"*.app
xorrisofs -quiet -D -l -V "Industrial Messiah" -no-pad -R -uid 0 -gid 0 -o "$T/raw" "$T/in"; python3 -I "$HERE/dmg.py" "$T/raw" "$2"; ls -la "$2"
