#!/usr/bin/env bash
# version.sh : the number this build gets, as lines for $GITHUB_OUTPUT. Every merge into main that changes the game is published, so every build needs one of its own:
# `version`  Data.VERSION, where it is higher than all that is published. Else the newest published one with its last number raised by one. A pushed tag v1.2.3 is 1.2.3.
# `last`     the newest published one, "" before the first
# `news`     what the row "next" in scripts/news.gd is called in this build: `version`, or `last` if nothing was written into it since. Then the menu does not open it again.
# Nothing is written into the repository. tools/ci/stamp.sh puts it into the files right before they are exported.
set -euo pipefail; cd "$(dirname "$0")/../.."; R=repos/$GITHUB_REPOSITORY
next() { awk '/^\t\["next", \[/ { on = 1 } on { print } on && /^\t\]\],/ { exit }'; }
L=$(gh api --paginate "$R/releases?per_page=100" --jq '.[] | select((.draft or .prerelease) | not) | .tag_name' | grep -xE 'v[0-9]+\.[0-9]+\.[0-9]+' | sort -V | tail -n 1 || true); L=${L#v}
V=$(sed -n 's/^const VERSION := "\(.*\)".*/\1/p' scripts/data.gd); [[ $V =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Data.VERSION is '$V', not three numbers" >&2; exit 1; }
if [[ ${GITHUB_REF:-} == refs/tags/v* ]]; then V=${GITHUB_REF_NAME#v}
elif [ -n "$L" ] && [ "$(printf '%s\n' "$V" "$L" | sort -V | tail -n 1)" = "$L" ]; then V=${L%.*}.$((${L##*.} + 1)); fi
N=$V; if [ -n "$L" ]; then WAS=$(gh api -H 'Accept: application/vnd.github.raw' "$R/contents/scripts/news.gd?ref=v$L" | next); [ "$WAS" != "$(next < scripts/news.gd)" ] || N=$L; fi
printf 'version=%s\nlast=%s\nnews=%s\n' "$V" "$L" "$N"
