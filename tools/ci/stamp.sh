#!/usr/bin/env bash
# stamp.sh VERSION NEWS : puts the number of this build into the files that carry it, just before they are exported. See version.sh.
set -euo pipefail; cd "$(dirname "$0")/../.."; [[ $1 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && $2 =~ ^([0-9]+\.[0-9]+\.[0-9]+|latest)$ ]]
put() { sed -E "s/$2/$3/" "$1" > stamp.tmp; cat stamp.tmp > "$1"; rm stamp.tmp; }   # sed -i is another one on a Mac
put scripts/data.gd '^const VERSION := "[^"]*"' "const VERSION := \"$1\""; put project.godot '^config\/version="[^"]*"' "config\/version=\"$1\""; put scripts/news.gd '^(	\[)"next"' "\\1\"$2\""
grep -qF "const VERSION := \"$1\"" scripts/data.gd; grep -qxF "config/version=\"$1\"" project.godot; if grep -q '^	\["next"' scripts/news.gd; then exit 1; fi; echo "This build is $1"
