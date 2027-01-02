#!/usr/bin/env bash
# tools/fort.sh OUT_PREFIX [view ...]   The fortress of a house, one picture for each view named in tools/fort.gd, without one all of them. The view `check` only says what it costs
# and what is wrong with it. HOUSE=1 (Gihon). FAR=1: made of what stands for it in the distance. SIZE=1600x1000
cd "$(dirname "$0")/.." || exit 1; export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-$(ls /opt/lavapipe/lvp_icd.json /usr/share/vulkan/icd.d/lvp*.json 2>/dev/null | head -1)}; S=${SIZE:-1600x1000}
timeout ${LIMIT:-900} xvfb-run -a -s "-screen 0 ${S}x24" "${GODOT:-godot}" --path . --rendering-method forward_plus --audio-driver Dummy --resolution "$S" res://tools/fort.tscn -- "$@" 2>&1 | grep -E "LOOK|SCRIPT ERROR|SHADER ERROR|^ERROR|at: .*res://" | sort | uniq -c | head -40
