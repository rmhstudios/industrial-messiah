#!/usr/bin/env bash
# stamp.sh VERSION NEWS : puts the number of this build into the files that carry it, just before they are exported. See version.sh. In the repository only Data.VERSION has it.
# project.godot gets two lines of its own: Windows and macOS show that number for the program, and the commit stands at the top of every log, see main.gd. And the news are sorted by version, see news.py.
set -euo pipefail; cd "$(dirname "$0")/../.."; [[ $1 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && $2 =~ ^([0-9]+\.[0-9]+\.[0-9]+|latest)$ ]]
put() { sed -E "s/$2/$3/" "$1" > stamp.tmp; cat stamp.tmp > "$1"; rm stamp.tmp; }   # sed -i is another one on a Mac
C=${GITHUB_SHA:-$(git rev-parse HEAD)}; C=${C::9}
put scripts/data.gd '^const VERSION := "[^"]*"' "const VERSION := \"$1\""; put project.godot '^\[application\]$' "[application]\\
config\/version=\"$1\"\\
config\/commit=\"$C\""
grep -qF "const VERSION := \"$1\"" scripts/data.gd; [ "$(grep '^config/version=' project.godot)" = "config/version=\"$1\"" ]
python3 -I tools/ci/news.py "$2"; echo "This build is $1"
