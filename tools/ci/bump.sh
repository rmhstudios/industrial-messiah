#!/usr/bin/env bash
# bump.sh [PULL] : a release is a pull request that changes the one line of VERSION and nothing else, and somebody other than its author has approved it. Whatever leaves
# VERSION alone passes. Compares the last commit with its first parent: that is the pull request by itself, in its own run as in the merge queue.
# PULL: its number, given in the merge queue, where the approval is asked for. In its own run nobody can have given it yet.
set -euo pipefail; cd "$(dirname "$0")/../.."; no() { echo "::error::$1"; exit 1; }
F=$(git diff --no-renames --name-only HEAD^1 HEAD); grep -qx VERSION <<< "$F" || { echo "No release: VERSION is as it was"; exit; }
git cat-file -e HEAD:VERSION 2> /dev/null || no "VERSION is gone"
git cat-file -e HEAD^1:VERSION 2> /dev/null || { echo "VERSION is new here"; exit; }
[ "$F" = VERSION ] || no "A release changes VERSION and nothing else. Put the rest into a pull request of its own: $(grep -vx VERSION <<< "$F" | head -n 5 | tr '\n' ' ')"
A=$(git show HEAD^1:VERSION); B=$(git show HEAD:VERSION); [ "$(git show HEAD:VERSION | wc -l)" = 1 ] && [[ $B =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || no "VERSION holds one line with three numbers, such as 1.2.3"
[ "$(git diff --summary HEAD^1 HEAD)" = "" ] || no "VERSION stays a plain file"
IFS=. read -r x y z <<< "$A"; [[ " $x.$y.$((z + 1)) $x.$((y + 1)).0 $((x + 1)).0.0 " == *" $B "* ]] || no "After $A comes $x.$y.$((z + 1)), $x.$((y + 1)).0 or $((x + 1)).0.0, not $B"
if [ -z "${1:-}" ]; then echo "Release $B. Somebody other than its author has to approve it before it goes into the merge queue" | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"; exit; fi
# What counts of everybody is their last word, and only about the files as they are now.
P=repos/$GITHUB_REPOSITORY/pulls/$1; read -r WHO SHA < <(gh api "$P" --jq '"\(.user.login) \(.head.sha)"'); [ -n "$SHA" ]
BY=$(for i in 1 2 3; do gh api "$P/reviews?per_page=100&page=$i" --jq '.[] | select(.state != "COMMENTED" and .state != "PENDING" and .user.type == "User" and (.author_association | IN("OWNER", "MEMBER", "COLLABORATOR"))) | "\(.user.login) \(.state) \(.commit_id)"'; done \
	| awk -v who="$WHO" -v sha="$SHA" '{ last[$1] = $2 " " $3 } END { for (i in last) if (i != who && last[i] == "APPROVED " sha) print i }')
[ -n "$BY" ] || no "Release $B needs the approval of somebody other than $WHO, given to its last commit. Then put it into the merge queue again"
echo "Release $B, approved by $(tr '\n' ' ' <<< "$BY")" | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
