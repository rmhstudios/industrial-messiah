#!/usr/bin/env bash
# tested.sh : prints the commit on which tests/all.sh has passed with exactly the files of this one, or nothing, and then main tests them itself.
# That is this commit, or the last one of the pull request it merges. Where the tests are still running it waits, up to WAIT seconds.
set -uo pipefail; R=repos/$GITHUB_REPOSITORY; HERE=${1:-$GITHUB_SHA}; END=$((SECONDS + ${WAIT:-1800})); T=$(gh api "$R/git/commits/$HERE" --jq .tree.sha) || exit 0
for c in "$HERE" $(gh api "$R/commits/$HERE/pulls" --jq '.[] | select(.head.repo.id == .base.repo.id) | .head.sha'); do
	[ "$(gh api "$R/git/commits/$c" --jq .tree.sha)" = "$T" ] || { echo "$c has other files, main went on meanwhile" >&2; continue; }
	while :; do
		s=$(gh api "$R/commits/$c/status?per_page=100" --jq '[.statuses[] | select(.context == "tests") | .state][0] // "none"') || s=unknown
		[ "$s" = pending ] || [ "$s" = unknown ] || break
		[ $SECONDS -lt $END ] || break
		echo "Its tests are running, waiting for them" >&2; sleep "${EVERY:-15}"
	done
	echo "$c: $s" >&2; if [ "$s" = success ]; then echo "$c"; exit 0; fi
done
exit 0
