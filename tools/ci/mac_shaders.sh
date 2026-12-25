#!/usr/bin/env bash
# Fetches the shaders a Mac compiled for the last release into mac_shaders/, for addons/mac_shaders to pack. Without them the build still works.
set -euo pipefail; cd "$(dirname "$0")/../.."; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; rm -rf mac_shaders; mkdir mac_shaders; touch mac_shaders/.gdignore
curl -fsSL --retry 5 -o "$T/mac.zip" "https://github.com/${GITHUB_REPOSITORY:-rmhstudios/industrial-messiah}/releases/latest/download/IndustrialMessiah-macos.zip" || { echo "::warning::No Mac release to take shaders from"; exit 0; }
python3 -I tools/ci/pck.py take "$T/mac.zip" mac_shaders
