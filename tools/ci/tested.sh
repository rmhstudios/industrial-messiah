#!/usr/bin/env bash
# tested.sh : prints the number of the pull request which says that tests/all.sh has passed with exactly the files of this commit, or nothing, and then main tests them
# itself. Only pull requests from a branch in this repository count: in a fork anybody could write that. Where the tests are running it waits, up to WAIT seconds.
set -uo pipefail; R=repos/$GITHUB_REPOSITORY; HERE=${1:-$GITHUB_SHA}; END=$((SECONDS + ${WAIT:-1800})); T=$(gh api "$R/git/commits/$HERE" --jq .tree.sha) || exit 0
for n in $(gh api "$R/commits/$HERE/pulls" --jq '.[] | select(.head.repo.id == .base.repo.id) | .number'); do
	while :; do
		s=$(gh api "$R/pulls/$n" --jq '.body // ""' | tr -d '\r' | sed -nE "s/^Tests: ([a-z]+), .* on \`$T\`\$/\1/p" | tail -n 1)
		[ "$s" = running ] && [ $SECONDS -lt $END ] || break
		echo "Its tests are running, waiting for them" >&2; sleep "${EVERY:-15}"
	done
	echo "$n: ${s:-says nothing about these files}" >&2; if [ "$s" = passed ]; then echo "$n"; exit 0; fi
done
exit 0
