#!/usr/bin/env bash
# Packs the three exported builds in dist/ and puts them on the Releases page. Run by CI, see .github/workflows/build.yml.
# A tag gets its own release. main replaces the pre-release "latest". DRY=1 only packs.
set -euo pipefail
cd "$(dirname "$0")/../.."; mkdir -p out; O=$PWD/out
(cd dist/IndustrialMessiah-windows && zip -qr "$O/IndustrialMessiah-windows.zip" .)
(cd dist/IndustrialMessiah-linux && chmod +x IndustrialMessiah.x86_64 && tar czf "$O/IndustrialMessiah-linux.tar.gz" .)
cp dist/IndustrialMessiah-macos/IndustrialMessiah.zip "$O/IndustrialMessiah-macos.zip"
cat > notes.md <<'N'
| System | File | First start |
|---|---|---|
| Windows | `IndustrialMessiah-windows.zip` | Unzip, run `IndustrialMessiah.exe`. SmartScreen warns because the build is not signed: *More info*, *Run anyway* |
| macOS (Apple and Intel) | `IndustrialMessiah-macos.zip` | Unzip, right click the app, *Open*. If it is still refused, allow it under *Privacy & Security* |
| Linux | `IndustrialMessiah-linux.tar.gz` | Unpack, run `./IndustrialMessiah.x86_64` |

Needs a graphics card with Vulkan 1.2, or Metal on a Mac. Everyone in a multiplayer game needs the same version.
N
ls -la out; [ -z "${DRY:-}" ] || exit 0
R="--repo $GITHUB_REPOSITORY"
if [[ $GITHUB_REF == refs/tags/* ]]; then
	if gh release view "$GITHUB_REF_NAME" $R > /dev/null 2>&1; then gh release upload "$GITHUB_REF_NAME" out/* --clobber $R
	else gh release create "$GITHUB_REF_NAME" out/* $R --title "Industrial Messiah ${GITHUB_REF_NAME#v}" --notes-file notes.md --verify-tag; fi
else
	printf '\nBuilt from `main` at %s.\n' "$GITHUB_SHA" >> notes.md
	gh release delete latest --cleanup-tag --yes $R 2> /dev/null || true
	gh release create latest out/* $R --prerelease --target "$GITHUB_SHA" --title "Latest build from main" --notes-file notes.md
fi
