#!/usr/bin/env bash
# Fetches the shaders a Mac compiled into mac_shaders/, for addons/mac_shaders to pack: from the newest build there is, the pre-release of main or the last release.
# What an earlier run of the same pull request left there goes first. Without them the build still works.
# mac_shaders.sh DIR : those of the newest build into DIR, whatever an earlier run has left. mac_bake.sh takes pieces from both.
# The newest by its date: "latest" is old while no run on main gets through, and then every branch had a Mac compile what the last release had already.
set -euo pipefail; cd "$(dirname "$0")/../.."; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
O=${1:-mac_shaders}
if [ $# = 0 ] && [ "${CI:-}" ] && [ -n "$(find mac_shaders -name '*.metal.cache' -print -quit 2> /dev/null)" ]; then echo "Shaders of an earlier run"; exit 0; fi
rm -rf "$O"; mkdir -p "$O"; touch "$O/.gdignore"; R=${GITHUB_REPOSITORY:-rmhstudios/industrial-messiah}; B=https://github.com/$R/releases
V=$(curl -fsSLI --retry 5 -o /dev/null -w '%{url_effective}' "$B/latest" || true); V=${V##*/}   # that page leads to the last numbered version
# "2026-12-31T06:22:34Z latest", the newest first. Nobody answers: as before, "latest" and then the last number
N=$(curl -fsSL --retry 2 ${GH_TOKEN:+-H "Authorization: Bearer $GH_TOKEN"} "https://api.github.com/repos/$R/releases?per_page=20" 2> /dev/null | python3 -Ic 'import json, sys
print(max(((a["updated_at"], r["tag_name"]) for r in json.load(sys.stdin) if not r["draft"] for a in r["assets"] if a["name"] == "IndustrialMessiah-%s-macos.zip" % r["tag_name"]))[1])' 2> /dev/null || true)
for f in ${N:+"$N/IndustrialMessiah-$N"} "latest/IndustrialMessiah-latest" "$V/IndustrialMessiah-$V" "latest/IndustrialMessiah" "$V/IndustrialMessiah"; do   # the last two: names up to 0.5.1
	if curl -fsSL --retry 5 -o "$T/mac.zip" "$B/download/$f-macos.zip"; then echo "Shaders of ${f%%/*}"; python3 -I tools/ci/pck.py take "$T/mac.zip" "$O"; exit; fi
done
echo "::warning::No Mac build to take shaders from"
