#!/usr/bin/env bash
# version.sh : the number this build gets, as lines for $GITHUB_OUTPUT. A merge into main is published under a number only if somebody has raised VERSION. See release.sh.
# `version`  what VERSION says, where it is higher than all that is published. Else the newest published one: such a build is only the pre-release from main, and goes over to the
#            next number like the others.
# `last`     the newest published one, "" before the first
# `news`     what the news that are in no version yet are called in this build, see news.py: `version` if it is a new one, else "latest"
# Nothing is written into the repository. tools/ci/stamp.sh puts it into the files right before they are exported.
set -euo pipefail; cd "$(dirname "$0")/../.."; R=repos/$GITHUB_REPOSITORY
L=$(gh api --paginate "$R/releases?per_page=100" --jq '.[] | select((.draft or .prerelease) | not) | .tag_name' | grep -xE 'v[0-9]+\.[0-9]+\.[0-9]+' | sort -V | tail -n 1 || true); L=${L#v}
V=$(cat VERSION); [[ $V =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "VERSION says '$V', not three numbers" >&2; exit 1; }
V=$(printf '%s\n' "$V" "$L" | sort -V | tail -n 1)
N=$V; [ "$V" != "$L" ] || N=latest
printf 'version=%s\nlast=%s\nnews=%s\n' "$V" "$L" "$N"
