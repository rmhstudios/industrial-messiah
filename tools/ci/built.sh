#!/usr/bin/env bash
# built.sh TREE VERSION-NEWS [tested] : prints the id of the run, of a pull request or the merge queue, that already built and tested exactly these files under this number, or nothing.
# With `tested` one will do that has only run the tests: most runs of pull requests leave the builds to the merge queue.
# TREE is git's name for the whole content of a commit. Every such run leaves an artifact called tree-TREE-VERSION-NEWS, see version.sh. The number is in the builds: if another merge took it meanwhile, they are of no use. Only runs of our own build.yml
# from a branch in this repository count, and only if everything in them passed: a fork could call its artifact anything.
# main moves the moment ci-passed is green, a little before the run is through. It is waited for, up to WAIT seconds, as long as nothing in it has failed.
set -uo pipefail; R=repos/$GITHUB_REPOSITORY; [ -n "${2:-}" ] || exit 0; END=$((SECONDS + ${WAIT:-2700}))
for i in $(gh api "$R/actions/artifacts?name=tree-$1-$2&per_page=20" --jq '.artifacts[] | select(.expired | not) | select(.workflow_run.head_repository_id == .workflow_run.repository_id) | .workflow_run.id'); do
	while :; do
		s=$(gh api "$R/actions/runs/$i" --jq 'if .path == ".github/workflows/build.yml" and (.event == "pull_request" or .event == "merge_group" or (.event == "workflow_dispatch" and .head_branch == "main")) and .head_repository.id == .repository.id then (if .status == "completed" then .conclusion else "going" end) else "foreign" end') || s=unknown
		[ "$s" = going ] || [ "$s" = unknown ] || break
		[ $SECONDS -lt $END ] || break
		bad=$(gh api "$R/actions/runs/$i/jobs?per_page=100" --jq '[.jobs[] | select(.conclusion == "failure" or .conclusion == "cancelled" or .conclusion == "timed_out") | .name] | join(", ")') || bad=
		if [ -n "$bad" ]; then echo "Run $i did not pass: $bad" >&2; break; fi
		echo "Run $i has the same files and is still at it, waiting for it" >&2; sleep "${EVERY:-20}"
	done
	[ "$s" = success ] || continue
	p=$(gh api "$R/actions/runs/$i/jobs?per_page=100" --jq '[.jobs[] | select(.name == "ci-passed" and .conclusion == "success")] | length')   # runs from before there was one did not test
	[ "$p" = 1 ] || continue
	if [ "${3:-}" = tested ]; then echo "$i"; exit 0; fi
	n=$(gh api "$R/actions/runs/$i/artifacts?per_page=100" --jq '[.artifacts[] | select(.expired | not) | .name | select(. == "native-mac" or . == "pack")] | length')
	if [ "$n" = 2 ]; then echo "$i"; exit 0; fi
done
exit 0
