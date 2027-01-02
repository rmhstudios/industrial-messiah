#!/usr/bin/env bash
# tools/captain.sh OUT_PREFIX [shot ...]   The captains and the angels in bonds, posed by the joints they are to be moved by. Shots are named in tools/captain.gd, or a file.json with
# more of them. SIZE=1600x1000. The poses are tables of where a hand and a blade are, as in strokes.rs, so whoever builds a fight can begin with them.
cd "$(dirname "$0")/.." || exit 1; export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-$(ls /usr/share/vulkan/icd.d/lvp*.json 2>/dev/null | head -1)}; S=${SIZE:-1600x1000}
timeout ${LIMIT:-550} xvfb-run -a -s "-screen 0 ${S}x24" "${GODOT:-godot}" --path . --rendering-method forward_plus --audio-driver Dummy --resolution "$S" res://tools/captain.tscn -- "$@" 2>&1 | tee "${LOG:-/dev/null}" | grep -E "LOOK|SCRIPT ERROR|SHADER ERROR|Parse Error|^ERROR|at: .*res://" | sort | uniq -c | head -20
