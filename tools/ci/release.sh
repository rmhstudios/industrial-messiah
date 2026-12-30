#!/usr/bin/env bash
# Packs the three exported builds in dist/, the one for Windows as a zip and as one single file, and puts them on the Releases page. Run by CI, see .github/workflows/build.yml.
# main publishes v<Data.VERSION> if it does not exist yet, and always replaces the pre-release "latest". A pushed tag v1.2.3
# works too. Under the table of downloads GitHub lists the pull requests merged since the last numbered version, by title.
# Games out there update themselves: scripts/update.gd looks for exactly these four file names, and for what is inside them now. Another name, and nobody gets the next version.
set -euo pipefail
cd "$(dirname "$0")/../.."; mkdir -p out; O=$PWD/out
(cd dist/IndustrialMessiah-windows && zip -qr "$O/IndustrialMessiah-windows.zip" .)
(cd dist/IndustrialMessiah-linux && chmod +x IndustrialMessiah.x86_64 && tar czf "$O/IndustrialMessiah-linux.tar.gz" .)
cp dist/IndustrialMessiah-macos/IndustrialMessiah.zip "$O/IndustrialMessiah-macos.zip"
python3 -I tools/ci/pck.py one dist/IndustrialMessiah-windows/IndustrialMessiah.exe "$O/IndustrialMessiah-windows.exe"
cat > notes.md <<'N'
| System | File | First start |
|---|---|---|
| Windows | `IndustrialMessiah-windows.exe` | The whole game in one file: run it. SmartScreen warns because the build is not signed: *More info*, *Run anyway* |
| Windows, a smaller download | `IndustrialMessiah-windows.zip` | Unzip all of it, run `IndustrialMessiah.exe`. SmartScreen warns here too |
| macOS 13 or newer, Apple silicon | `IndustrialMessiah-macos.zip` | Unzip, right click the app, *Open*. If it is still refused, allow it under *Privacy & Security* |
| Linux | `IndustrialMessiah-linux.tar.gz` | Unpack, run `./IndustrialMessiah.x86_64` |

Needs a graphics card with Vulkan 1.2, or Metal on a Mac. Everyone in a multiplayer game needs the same version.
N
ls -la out
R="--repo $GITHUB_REPOSITORY"
version() { # NAME: a permanent release. A second run for the same tag replaces its files
	if gh release view "$1" $R > /dev/null 2>&1; then gh release upload "$1" out/* --clobber $R
	else
		local last; last=$(gh release view $R --json tagName --jq .tagName 2> /dev/null || true)   # never the pre-release. Empty: this is the first
		gh release create "$1" out/* $R --latest --target "$GITHUB_SHA" --title "Industrial Messiah ${1#v}" --notes-file notes.md --generate-notes ${last:+--notes-start-tag "$last"}
	fi
}
if [[ $GITHUB_REF == refs/tags/* ]]; then version "$GITHUB_REF_NAME"; exit; fi
V=v$(sed -n 's/^const VERSION := "\(.*\)".*/\1/p' scripts/data.gd); [ "$V" != v ]
gh release view "$V" $R > /dev/null 2>&1 || version "$V"   # published once, later pushes leave it alone
printf '\nBuilt from `main` at %s.\n' "$GITHUB_SHA" >> notes.md
gh release delete latest --cleanup-tag --yes $R 2> /dev/null || true
gh release create latest out/* $R --prerelease --target "$GITHUB_SHA" --title "Latest build from main" --notes-file notes.md --generate-notes --notes-start-tag "$V"
