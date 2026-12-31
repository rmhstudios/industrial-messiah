#!/usr/bin/env bash
# Packs the exported builds in dist/ and puts them on the Releases page. Run by CI, see .github/workflows/build.yml.
# main publishes v$VERSION, the number from version.sh, if it is higher than $LAST, the newest one there, and always makes the pre-release from this commit, main-1a2b3c4,
# in place of the one before. Releases here are immutable: files that are out can never be replaced, and a name that was taken away can never be used again. So each
# build has a name of its own. A pushed tag v1.2.3 works too. Under the table of downloads GitHub lists the pull requests merged since the last numbered version, by title,
# and notes.py makes plain text of the titles.
# For people there is one file for each system: IndustrialMessiah-1.2.3.exe, .dmg and .tar.gz. Beside them lie those the game fetches by itself, called by what they
# are for: IndustrialMessiah-v1.2.3-windows.exe. Games out there update themselves: scripts/update.gd looks for exactly these four names, and for what is inside them
# now. Another name, or one that is missing, and nobody gets the next version. mac_shaders.sh asks for the Mac build by that name, too.
set -euo pipefail
cd "$(dirname "$0")/../.."; rm -rf out pack; mkdir pack; O=$PWD/pack
(cd dist/IndustrialMessiah-windows && zip -qr "$O/windows.zip" .)
(cd dist/IndustrialMessiah-linux && chmod +x IndustrialMessiah.x86_64 && tar czf "$O/linux.tar.gz" .)
cp dist/IndustrialMessiah-macos/IndustrialMessiah.zip "$O/macos.zip"; tools/ci/dmg.sh "$O/macos.zip" "$O/mac.dmg"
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
merged() { # NAME [SINCE]: adds what was merged to notes.md. GitHub counts up to the tag if there is one, else up to this commit
	printf '\n' >> notes.md
	gh api "repos/$GITHUB_REPOSITORY/releases/generate-notes" -f tag_name="$1" -f target_commitish="$GITHUB_SHA" ${2:+-f previous_tag_name="$2"} --jq .body | python3 -I tools/ci/notes.py >> notes.md
}
out() { # NAME: is it published? Then it is whole, as it was a draft until all files were up. A run that was stopped halfway has left such a draft, which nobody sees. It goes
	local d; d=$(gh release view "$1" $R --json isDraft --jq .isDraft 2> /dev/null || true)
	if [ "$d" = true ]; then gh release delete "$1" --yes $R; fi; [ "$d" = false ]
}
version() { # NAME: a permanent release. A second run for the same tag leaves it as it is
	if out "$1"; then echo "$1 is out already" | tee -a "$GITHUB_STEP_SUMMARY"
	else called "$1"; merged "$1" "${LAST:+v$LAST}"; gh release create "$1" "${UP[@]}" $R --latest --target "$GITHUB_SHA" --title "Industrial Messiah ${1#v}" --notes-file notes.md; fi
}
if [[ $GITHUB_REF == refs/tags/* ]]; then version "$GITHUB_REF_NAME"; exit; fi
V=v$VERSION; [ "$V" != v ]
# A tag of this name on another commit: that one is this number, whether its files are up yet or not. Two games must never go out under one number.
TAG=$(gh api "repos/$GITHUB_REPOSITORY/git/matching-refs/tags/$V" --jq ".[] | select(.ref == \"refs/tags/$V\") | .object.sha")
if [ "$VERSION" != "$LAST" ] && [ -n "$TAG" ] && [ "$TAG" != "$GITHUB_SHA" ]; then echo "$V is the tag on $TAG, so this is only the pre-release" | tee -a "$GITHUB_STEP_SUMMARY"
elif [ "$VERSION" != "$LAST" ]; then version "$V"; else echo "Data.VERSION is not above $LAST, so this is only the pre-release" | tee -a "$GITHUB_STEP_SUMMARY"; fi
M=main-${GITHUB_SHA::7}
if ! out "$M"; then
	called "$M"; printf '\nBuilt from `main` at %s.\n' "$GITHUB_SHA" >> notes.md; merged "$M" "$V"
	gh release create "$M" "${UP[@]}" $R --prerelease --target "$GITHUB_SHA" --title "Latest build from main" --notes-file notes.md
fi
# Only now those before it, so that there always is one
gh api "repos/$GITHUB_REPOSITORY/releases?per_page=100" --jq '.[] | select(.prerelease) | .tag_name' | grep -xE 'latest|main-[0-9a-f]{7}' | grep -vxF "$M" | while read -r old; do gh release delete "$old" --cleanup-tag --yes $R < /dev/null; done || true
