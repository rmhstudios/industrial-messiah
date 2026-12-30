#!/usr/bin/env bash
# Packs the exported builds in dist/ and puts them on the Releases page. Run by CI, see .github/workflows/build.yml.
# main publishes v$VERSION, the number from version.sh, if the game has changed since v$LAST, and always replaces the pre-release "latest". A pushed tag v1.2.3
# works too. Under the table of downloads GitHub lists the pull requests merged since the last numbered version, by title.
# For people there is one file for each system: IndustrialMessiah-1.2.3.exe, .dmg and .tar.gz. Beside them lie those the game fetches by itself, called by what they
# are for: IndustrialMessiah-v1.2.3-windows.exe. Games out there update themselves: scripts/update.gd looks for exactly these four names, and for what is inside them
# now. Another name, or one that is missing, and nobody gets the next version. mac_shaders.sh asks for the Mac build by that name, too.
set -euo pipefail
cd "$(dirname "$0")/../.."; rm -rf out pack; mkdir pack; O=$PWD/pack
(cd dist/IndustrialMessiah-windows && zip -qr "$O/windows.zip" .)
(cd dist/IndustrialMessiah-linux && chmod +x IndustrialMessiah.x86_64 && tar czf "$O/linux.tar.gz" .)
cp dist/IndustrialMessiah-macos/IndustrialMessiah.zip "$O/macos.zip"; cp dist/IndustrialMessiah-dmg/IndustrialMessiah.dmg "$O/mac.dmg"
python3 -I tools/ci/pck.py one dist/IndustrialMessiah-windows/IndustrialMessiah.exe "$O/windows.exe"
cat > notes.txt <<'N'
| System | Download | First start |
|---|---|---|
| Windows | FILE.exe | Run it, the whole game is in it. SmartScreen warns because the build is not signed: *More info*, *Run anyway* |
| macOS 13 or newer, Apple silicon | FILE.dmg | Open it and pull the game into *Applications*. The first time macOS refuses, because the build is not signed: *System Settings*, *Privacy & Security*, *Open Anyway* |
| Linux | FILE.tar.gz | Unpack, run `./IndustrialMessiah.x86_64` |

Needs a graphics card with Vulkan 1.2, or Metal on a Mac. Everyone in a multiplayer game needs the same version. The files called *for updates* are what the game fetches by itself.
N
ls -la pack
R="--repo $GITHUB_REPOSITORY"
called() { # NAME: out/ and notes.md for the release of that name, and in UP what is uploaded, with the words the page shows for it behind a #
	rm -rf out; mkdir out; UP=(); local f n=IndustrialMessiah-${1#v}
	ln pack/windows.exe "out/$n.exe"; ln pack/mac.dmg "out/$n.dmg"; ln pack/linux.tar.gz "out/$n.tar.gz"; UP=(out/*)
	for f in windows.exe windows.zip macos.zip linux.tar.gz; do ln "pack/$f" "out/IndustrialMessiah-$1-$f"; UP+=("out/IndustrialMessiah-$1-$f#for updates: $f"); done
	sed -E "s#FILE(\.[a-z.]+)#[$n\1](https://github.com/$GITHUB_REPOSITORY/releases/download/$1/$n\1)#" notes.txt > notes.md
}
version() { # NAME: a permanent release. A second run for the same tag replaces its files. One that was stopped halfway has left a draft, which nobody sees
	called "$1"; local d; d=$(gh release view "$1" $R --json isDraft --jq .isDraft 2> /dev/null || true)
	if [ "$d" = true ]; then gh release delete "$1" --yes $R; fi
	if [ "$d" = false ]; then gh release upload "$1" "${UP[@]}" --clobber $R
	else gh release create "$1" "${UP[@]}" $R --latest --target "$GITHUB_SHA" --title "Industrial Messiah ${1#v}" --notes-file notes.md --generate-notes ${LAST:+--notes-start-tag "v$LAST"}; fi
}
# What a player gets has changed since the last version. Words, tests and CI alone are no reason to have everybody load 400 MB
changed() { [ -z "$LAST" ] || ! git diff --quiet "v$LAST" HEAD -- . :!docs ':!*.md' :!.github :!tests :!tools :!media; }
if [[ $GITHUB_REF == refs/tags/* ]]; then version "$GITHUB_REF_NAME"; exit; fi
V=v$VERSION; [ "$V" != v ]; [ -z "$LAST" ] || git fetch -q --depth 1 origin "+refs/tags/v$LAST:refs/tags/v$LAST"
if changed; then version "$V"; else echo "Nothing in the game is new since $LAST" | tee -a "$GITHUB_STEP_SUMMARY"; V=v$LAST; fi
called latest; printf '\nBuilt from `main` at %s.\n' "$GITHUB_SHA" >> notes.md
gh release delete latest --cleanup-tag --yes $R 2> /dev/null || true
gh release create latest "${UP[@]}" $R --prerelease --target "$GITHUB_SHA" --title "Latest build from main" --notes-file notes.md --generate-notes --notes-start-tag "$V"
