#!/usr/bin/env bash
# What a hostile guest can send to a host, and a hostile host to a guest: every request with anything in it, and bytes into all that reads them. Nobody's game may end, and nothing
# impossible may stay in the world. Values of a wrong kind may write an error and change nothing. Always the same things, so it never fails by luck. SEEDS="1 2": others, by hand.
cd "$(dirname "$0")/.." || exit 1; D=$(mktemp -d); trap 'rm -rf "$D"' EXIT; R=0; read -ra S <<< "${SEEDS:-1 2}"
for s in "${S[@]}"; do for w in guest host; do echo "$w $s"; done; done | xargs -P "${JOBS:-$(nproc)}" -L1 sh -c 'timeout -k 5 240 "$1" --headless --path . -s tests/hostile.gd -- "$2" "$3" "$0/$2$3.last" > "$0/$2$3" 2>&1; echo "exit $?" >> "$0/$2$3"' "$D" "${GODOT:-godot}"
for s in "${S[@]}"; do for w in guest host; do
	grep -E '^HOSTILE|^  FAIL' "$D/$w$s"; if ! grep -qx 'exit 0' "$D/$w$s" || ! grep -q '^HOSTILE' "$D/$w$s"; then R=1; echo "  FAIL $w $s ended with $(tail -n 1 "$D/$w$s"), the last it was sent: $(head -c 700 "$D/$w$s.last")"; grep -iE 'panicked|index out|Parse Error|Compile Error' -A2 "$D/$w$s" | head -n 8; fi
done; done; [ $R = 0 ] && echo "HOSTILE OK"; exit $R
