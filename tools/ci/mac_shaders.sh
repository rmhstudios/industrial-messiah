#!/usr/bin/env bash
# Fetches the shaders a Mac compiled into mac_shaders/, for addons/mac_shaders to pack: from the newest build of main, or else the last release.
# What an earlier run of the same pull request left there goes first. Without them the build still works.
set -euo pipefail; cd "$(dirname "$0")/../.."; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
if [ "${CI:-}" ] && [ -n "$(find mac_shaders -name '*.metal.cache' -print -quit 2> /dev/null)" ]; then echo "Shaders of an earlier run"; exit 0; fi
rm -rf mac_shaders; mkdir mac_shaders; touch mac_shaders/.gdignore; B=https://github.com/${GITHUB_REPOSITORY:-rmhstudios/industrial-messiah}/releases
for f in download/latest latest/download; do
	if curl -fsSL --retry 5 -o "$T/mac.zip" "$B/$f/IndustrialMessiah-macos.zip"; then python3 -I tools/ci/pck.py take "$T/mac.zip" mac_shaders; exit; fi
done
echo "::warning::No Mac build to take shaders from"
