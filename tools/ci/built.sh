#!/usr/bin/env bash
# built.sh TREE : prints the id of the pull request run that already built and tested exactly these files, or nothing, and then all is built anew.
# TREE is git's name for the whole content of a commit. Every pull request run leaves an artifact called tree-TREE. Only runs of our own build.yml
# from a branch in this repository count, and only if everything in them passed: a fork could call its artifact anything.
set -uo pipefail; R=repos/$GITHUB_REPOSITORY; [ -n "${1:-}" ] || exit 0
for i in $(gh api "$R/actions/artifacts?name=tree-$1&per_page=20" --jq '.artifacts[] | select(.expired | not) | select(.workflow_run.head_repository_id == .workflow_run.repository_id) | .workflow_run.id'); do
	ok=$(gh api "$R/actions/runs/$i" --jq '.path == ".github/workflows/build.yml" and .event == "pull_request" and .conclusion == "success" and .head_repository.id == .repository.id')
	n=$(gh api "$R/actions/runs/$i/artifacts?per_page=100" --jq '[.artifacts[] | select(.expired | not) | .name | select(. == "native-mac" or startswith("IndustrialMessiah-"))] | length')
	if [ "$ok" = true ] && [ "$n" = 4 ]; then echo "$i"; exit 0; fi
done
exit 0
