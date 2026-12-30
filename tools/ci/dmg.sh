#!/usr/bin/env bash
# dmg.sh ZIP OUT.dmg : the Mac app as one file. It opens with a double click and shows the app beside the folder it is pulled into: an app is a folder itself, and no
# download can be that. Needs a Mac. Then the app is started once from there, as the updater tries a new version.
set -euo pipefail; T=$(mktemp -d); M=$T/mount; mkdir -p "$T/in" "$M" "$(dirname "$2")"; trap 'hdiutil detach -quiet -force "$M" 2> /dev/null || true; rm -rf "$T"' EXIT
ditto -x -k "$1" "$T/in"; codesign --verify --deep --strict "$T"/in/*.app; ln -s /Applications "$T/in/Applications"
for i in 1 2 3; do hdiutil create -quiet -volname "Industrial Messiah" -srcfolder "$T/in" -fs HFS+ -format UDZO -ov "$2" && break; [ $i != 3 ]; sleep 5; done   # now and then it says that its own disk is busy
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$M" "$2"; [ "$(readlink "$M/Applications")" = /Applications ]; codesign --verify --deep --strict "$M"/*.app
X=("$M"/*.app/Contents/MacOS/*); HOME=$T perl -e 'alarm 120; exec @ARGV' "${X[0]}" --headless -- --trial "$T/trial" > "$T/log" 2>&1 || true
[ -s "$T/trial" ] || { tail -n 30 "$T/log"; echo "The app does not start"; exit 1; }; echo "Starts: $(head -c 200 "$T/trial")"; ls -la "$2"
