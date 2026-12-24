#!/usr/bin/env bash
# Opens every window and stages every situation of the interface without a screen, in several sizes, and reports what does
# not fit: plates that meet, letters cut off or over each other. To see it: tools/shot.sh OUT 1600x900 ui, with EXTRA="--hud x".
# A size is what the interface gets to draw in: the window fitted to 1600x900, divided by the interface scale.
cd "$(dirname "$0")/.."; R=0
for q in ${SIZES:-1600x900 1600x1000 2150x900 1333x750 1143x643 1000x562 2286x1286}; do
	O=$(timeout 100 "${GODOT:-godot}" --headless --path . --fixed-fps 15 -- --shot ui --hud x --preset 0 --out x.png --room $q $EXTRA 2>&1); L=$(echo "$O" | grep -E '^UI |SCRIPT ERROR|^ERROR|at: .*res://' | sort | uniq -c)
	echo "$O" | grep -qF "ROOM (${q%x*}.0, ${q#*x}.0)" || L="$L the size did not take: $(echo "$O" | grep ROOM)"
	if [ -n "$L" ]; then echo "== $q"; echo "$L"; R=1; fi; done; [ $R = 0 ] && echo "UI OK" || echo "UI FAILED"; exit $R
