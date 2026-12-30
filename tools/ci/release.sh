#!/usr/bin/env bash
# Packs the three exported builds in dist/, the one for Windows as a zip and as one single file, and puts them on the Releases page. Run by CI, see .github/workflows/build.yml.
# main publishes v<Data.VERSION> if it does not exist yet, and always replaces the pre-release "latest". A pushed tag v1.2.3
# works too. Under the table of downloads GitHub lists the pull requests merged since the last numbered version, by title.
# Every file is called after its release: IndustrialMessiah-v1.2.3-windows.exe, and IndustrialMessiah-latest-windows.exe in the pre-release.
# mac_shaders.sh asks for the Mac build by that name.
# Games out there update themselves: scripts/update.gd looks for exactly these four names, and for what is inside them now. Another name, and nobody gets the next version.
set -euo pipefail
cd "$(dirname "$0")/../.."; rm -rf out pack; mkdir pack; O=$PWD/pack
(cd dist/IndustrialMessiah-windows && zip -qr "$O/windows.zip" .)
(cd dist/IndustrialMessiah-linux && chmod +x IndustrialMessiah.x86_64 && tar czf "$O/linux.tar.gz" .)
cp dist/IndustrialMessiah-macos/IndustrialMessiah.zip "$O/macos.zip"
python3 -I tools/ci/pck.py one dist/IndustrialMessiah-windows/IndustrialMessiah.exe "$O/windows.exe"
cat > notes.txt <<'N'
| System | File | First start |
|---|---|---|
| Windows | `IndustrialMessiah-NAME-windows.exe` | The whole game in one file: run it. SmartScreen warns because the build is not signed: *More info*, *Run anyway* |
| Windows, a smaller download | `IndustrialMessiah-NAME-windows.zip` | Unzip all of it, run `IndustrialMessiah.exe`. SmartScreen warns here too |
| macOS 13 or newer, Apple silicon | `IndustrialMessiah-NAME-macos.zip` | Unzip, right click the app, *Open*. If it is still refused, allow it under *Privacy & Security* |
| Linux | `IndustrialMessiah-NAME-linux.tar.gz` | Unpack, run `./IndustrialMessiah.x86_64` |

Needs a graphics card with Vulkan 1.2, or Metal on a Mac. Everyone in a multiplayer game needs the same version.
N
ls -la pack
R="--repo $GITHUB_REPOSITORY"
called() { # NAME: out/ and notes.md for the release of that name
	rm -rf out; mkdir out; local f; for f in pack/*; do ln "$f" "out/IndustrialMessiah-$1-${f#pack/}"; done
	sed "s/IndustrialMessiah-NAME-/IndustrialMessiah-$1-/" notes.txt > notes.md
}
version() { # NAME: a permanent release. A second run for the same tag replaces its files
	called "$1"
	if gh release view "$1" $R > /dev/null 2>&1; then gh release upload "$1" out/* --clobber $R
	else
		local last; last=$(gh release view $R --json tagName --jq .tagName 2> /dev/null || true)   # never the pre-release. Empty: this is the first
		gh release create "$1" out/* $R --latest --target "$GITHUB_SHA" --title "Industrial Messiah ${1#v}" --notes-file notes.md --generate-notes ${last:+--notes-start-tag "$last"}
	fi
}
if [[ $GITHUB_REF == refs/tags/* ]]; then version "$GITHUB_REF_NAME"; exit; fi
V=v$(sed -n 's/^const VERSION := "\(.*\)".*/\1/p' scripts/data.gd); [ "$V" != v ]
gh release view "$V" $R > /dev/null 2>&1 || version "$V"   # published once, later pushes leave it alone
called latest; printf '\nBuilt from `main` at %s.\n' "$GITHUB_SHA" >> notes.md
gh release delete latest --cleanup-tag --yes $R 2> /dev/null || true
gh release create latest out/* $R --prerelease --target "$GITHUB_SHA" --title "Latest build from main" --notes-file notes.md --generate-notes --notes-start-tag "$V"
