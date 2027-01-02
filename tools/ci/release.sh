#!/usr/bin/env bash
# Puts what pack.sh has packed, in pack/, on the Releases page. Run by CI, see .github/workflows/publish.yml.
# main publishes v$VERSION, the number from version.sh, if it is higher than $LAST, the newest one there, and always makes the pre-release from this commit, main-1a2b3c4,
# in place of the one before. The tag comes with it. Releases here are immutable: files that are out can never be replaced, and a name that was taken away can never be used
# again. So each build has a name of its own. Under the table of downloads stands what scripts/news/ says is new since the last numbered version, and a link to all commits.
# A step of the workflow reads from $GITHUB_OUTPUT which version is out, and has its trailer filmed.
# For people there is one file for each system: IndustrialMessiah-1.2.3.exe, .dmg and .tar.gz. Beside them lie those the game fetches by itself, called by what they
# are for: IndustrialMessiah-v1.2.3-windows.exe. Games out there update themselves: scripts/update.gd looks for exactly these four names, and for what is inside them
# now. Another name, or one that is missing, and nobody gets the next version. Since 0.7 a game loads only what it lacks, by the lists called .parts, and on Linux from linux.tar. mac_shaders.sh asks for the Mac build by that name, too.
set -euo pipefail
cd "$(dirname "$0")/../.."
cat > notes.txt <<'N'
| System | Download | Install |
|---|---|---|
| Windows | FILE.exe | Run the file. If SmartScreen blocks it: *More info* > *Run anyway*. |
| macOS 13 or newer, Apple silicon | FILE.dmg | Open the file and drag the game to *Applications*. If macOS blocks the first start: *System Settings* > *Privacy & Security* > *Open Anyway*. |
| Linux, 64-bit | FILE.tar.gz | Unpack it and run `./IndustrialMessiah.x86_64`. |

- **Graphics card:** Vulkan 1.2 on Windows and Linux, Metal on macOS.
- **Multiplayer:** all players need the same version.
- **Updates:** the game updates itself. Ignore the files marked *for updates*.
N
ls -la pack
R="--repo $GITHUB_REPOSITORY"
called() { # NAME: out/ and notes.md for the release of that name, and in UP what is uploaded, with the words the page shows for it behind a #
	rm -rf out; mkdir out; UP=(); local f n=IndustrialMessiah-${1#v}
	ln pack/windows.exe "out/$n.exe"; ln pack/mac.dmg "out/$n.dmg"; ln pack/linux.tar.gz "out/$n.tar.gz"; UP=(out/*)
	for f in windows.exe windows.zip macos.zip linux.tar.gz; do ln "pack/$f" "out/IndustrialMessiah-$1-$f"; UP+=("out/IndustrialMessiah-$1-$f#for updates: $f"); done
	if [[ $1 = v* ]]; then for f in linux.tar windows.exe.parts macos.zip.parts linux.tar.parts; do ln "pack/$f" "out/IndustrialMessiah-$1-$f"; UP+=("out/IndustrialMessiah-$1-$f#for updates: $f"); done; fi   # nobody updates to a build from main
	sed -E "s#FILE(\.[a-z.]+)#[$n\1](https://github.com/$GITHUB_REPOSITORY/releases/download/$1/$n\1)#" notes.txt > notes.md
}
changes() { # NAME VERSION [SINCE]: adds what is new to notes.md. VERSION is the number this page is for, whose own tag does not count, or 0.0.0
	local n; n=$(python3 -I tools/ci/news.py list "$2")
	if [ "$n" ]; then printf '\n## Changes\n\n%s\n' "$n" >> notes.md; fi
	if [ "${3:-}" ]; then printf '\n[All commits since %s](https://github.com/%s/compare/%s...%s)\n' "${3#v}" "$GITHUB_REPOSITORY" "$3" "$1" >> notes.md; fi
}
out() { # NAME: is it published? Then it is whole, as it was a draft until all files were up. A run that was stopped halfway has left such a draft, which nobody sees. It goes
	local d; d=$(gh release view "$1" $R --json isDraft --jq .isDraft 2> /dev/null || true)
	if [ "$d" = true ]; then gh release delete "$1" --yes $R; fi; [ "$d" = false ]
}
version() { # NAME: a permanent release. A second run for the same tag leaves it as it is
	if out "$1"; then echo "$1 is out already" | tee -a "$GITHUB_STEP_SUMMARY"
	else called "$1"; changes "$1" "${1#v}" "${LAST:+v$LAST}"; gh release create "$1" "${UP[@]}" $R --latest --target "$GITHUB_SHA" --title "Industrial Messiah ${1#v}" --notes-file notes.md; fi
	echo "released=${1#v}" >> "${GITHUB_OUTPUT:-/dev/null}"
}
V=v$VERSION; [ "$V" != v ]
# A tag of this name on another commit: somebody else's. Two games must never go out under one number.
TAG=$(gh api "repos/$GITHUB_REPOSITORY/git/matching-refs/tags/$V" --jq ".[] | select(.ref == \"refs/tags/$V\") | .object.sha")
if [ "$VERSION" != "$LAST" ] && [ -n "$TAG" ] && [ "$TAG" != "$GITHUB_SHA" ]; then echo "$V is the tag on $TAG, so this is only the pre-release" | tee -a "$GITHUB_STEP_SUMMARY"
elif [ "$VERSION" != "$LAST" ]; then version "$V"; else echo "VERSION is not above $LAST, so this is only the pre-release" | tee -a "$GITHUB_STEP_SUMMARY"; fi
M=main-${GITHUB_SHA::7}
if ! out "$M"; then
	called "$M"; printf '**Test build** of commit %s. It can be unstable, and older versions may not open worlds saved with it. Stable version: [%s](https://github.com/%s/releases/latest).\n\n' "$GITHUB_SHA" "$VERSION" "$GITHUB_REPOSITORY" | cat - notes.md > notes.tmp; mv notes.tmp notes.md
	changes "$M" 0.0.0 "$V"
	gh release create "$M" "${UP[@]}" $R --prerelease --target "$GITHUB_SHA" --title "Latest build from main" --notes-file notes.md
fi
# Only now those before it, so that there always is one
gh api "repos/$GITHUB_REPOSITORY/releases?per_page=100" --jq '.[] | select(.prerelease) | .tag_name' | grep -xE 'latest|main-[0-9a-f]{7}' | grep -vxF "$M" | while read -r old; do gh release delete "$old" --cleanup-tag --yes $R < /dev/null; done || true
