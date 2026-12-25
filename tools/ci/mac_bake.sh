#!/usr/bin/env bash
# On a Mac, after a release: if the Mac build in dist/ lacks shaders the Linux build in linux/ has, builds it again here, where Godot can
# compile them, and puts it in place of the published one. The next builds take their shaders from there.
set -euo pipefail; cd "$(dirname "$0")/../.."; P=$(ls linux/*.pck); python3 -I tools/ci/pck.py same dist/IndustrialMessiah.zip "$P" | tee bake.txt
if grep -q ', 0 missing' bake.txt; then exit 0; fi
mkdir -p build/macos; O=build/macos/IndustrialMessiah-macos.zip
"${GODOT:-godot}" --path . --rendering-method forward_plus --audio-driver Dummy --export-release macOS "$O" 2>&1 | tee export.txt | grep -vE '^\[ *[0-9]+% \]' || true
grep -q baking_shaders export.txt; python3 -I tools/ci/pck.py same "$O" "$P"; tools/ci/mac_start.sh "$O"
[ "${GITHUB_REF:-}" = refs/heads/main ] || exit 0
R="--repo $GITHUB_REPOSITORY"; V=v$(sed -n 's/^const VERSION := "\(.*\)".*/\1/p' scripts/data.gd)
for t in latest "$V"; do if [ "$(gh release view "$t" $R --json targetCommitish --jq .targetCommitish)" = "$GITHUB_SHA" ]; then gh release upload "$t" "$O" --clobber $R; fi; done
