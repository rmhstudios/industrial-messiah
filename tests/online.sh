#!/usr/bin/env bash
# Worlds that live on the site: real games against a stand-in for RMH Studios and its crossing, see tests/online.py. A minute or two. LOUD=1 says every step, JOBS=n plays n scenes side by side. Each has up to four games
# in real time, so more than two at once are too much for four cores. HALF=1 or 2 takes every other scene: for two machines.
# crew: sign in, a garden with a password, wrong words, and three who leave one after the other while the garden goes on. crash: the host is killed. beats: the site loses two of the host's calls in a row. line: what goes over the crossing, and somebody
# who is shut out. cut: the line of a guest dies while the host goes on, and they are back with him in seconds. moved: addresses change in the middle of the game, and nobody has to come in again. heir: who should take over cannot. two: a host who stood still for too long finds another in his place. away: the site does not answer as the last one leaves, a save goes online and comes back, somebody is shut out.
# blocked: nobody gets through to the crossing, then only the host does not, and each reads why. CROSSING=/path/to/rmh-crossing: the real service of the site in place of the stand-in.
# cloud: one player on two computers, whose own worlds are on the account, see scripts/cloud.gd. cloud_rough: lost answers, no line, a game that is killed, many worlds at once, two people on one computer. cloud_shelf: names, files, order, deleting.
cd "$(dirname "$0")/.." || exit 1
if [ $# = 0 ] && [ "${HALF:-}" ]; then read -ra all < <(sed -nE "s/.* or \['(.*)'\]; top = .*/\1/p" tests/online.py | sed "s/', '/ /g"); for i in "${!all[@]}"; do [ $((i % 2 + 1)) != "$HALF" ] || set -- "$@" "${all[i]}"; done; [ $# != 0 ] || exit 1; fi
exec python3 tests/online.py "${PORT:-27000}" "$@"
