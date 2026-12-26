#!/usr/bin/env bash
# Runs every unit test in parallel processes. Usage: tests/run.sh [test_name ...]
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; T=("$@"); [ $# -eq 0 ] && mapfile -t T < <(grep -oE '^func test_[a-z_0-9]+' tests/unit.gd | cut -c6-)
D=$(mktemp -d); trap 'rm -rf "$D"' EXIT
printf '%s\n' "${T[@]}" | xargs -P "$(nproc)" -I{} sh -c "timeout -k 5 120 $G --headless --path . -s tests/unit.gd -- {} >$D/{} 2>&1 || echo 'NONZERO {}' >>$D/{}"
[ $# -eq 0 ] && { for i in cockpit carried smitten line goodbye; do { timeout -k 5 120 $G --headless --path . -s tests/$i.gd >$D/$i 2>&1 || echo "NONZERO $i" >>$D/$i; } & done; wait; }
grep -hE 'ms$|FAIL|NONZERO|SCRIPT ERROR|Parse Error|at: .*res://|  tick|  water' "$D"/* | grep -v 'checks, 0 failed' ; if grep -qE 'FAIL|NONZERO|SCRIPT ERROR' "$D"/*; then
	for f in $(grep -lE 'FAIL|NONZERO|SCRIPT ERROR' "$D"/*); do echo "== ${f##*/}"; tail -40 "$f"; done; trap - EXIT; echo "all logs: $D"; echo "TESTS FAILED"; exit 1
fi; echo "ALL TESTS PASSED"
