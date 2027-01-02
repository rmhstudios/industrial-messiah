#!/usr/bin/env bash
# Raids on a base nobody is at: automatic defence must keep it, whoever comes and however they fight. Every row is a game of its own, as many at once as there
# are cores (JOBS=2 for fewer). `all` prints the whole table (2 minutes), `styles` how each house fares at several ranks.
cd "$(dirname "$0")/.." || exit 1; D=$(mktemp -d); trap '[ $? != 0 ] || rm -rf "$D"' EXIT; N=16; [[ " $* " != *" all "* ]] || N=7; [[ " $* " != *" styles "* ]] || N=4
seq 0 $((N - 1)) | xargs -P "${JOBS:-$(nproc)}" -I{} sh -c 'timeout 600 "$@" row {} > "$0/$(printf %02d {})" 2>&1 || echo "NONZERO {}" >> "$0/$(printf %02d {})"' "$D" "${GODOT:-godot}" --headless --path . -s tests/defence.gd -- "$@"
cat "$D"/* | grep -vE '^Godot|^Initialize|^$|^NONZERO'; if grep -qE '^NONZERO|SCRIPT ERROR' "$D"/*; then echo "DEFENCE FAILED"; exit 1; fi
