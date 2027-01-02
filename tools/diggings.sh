#!/usr/bin/env bash
# tools/diggings.sh OUT_PREFIX [view ...]   The manna works of the four houses, one picture for each view named in tools/diggings.gd. FAR=1: as in the distance. SIZE=1600x900
cd "$(dirname "$0")/.." || exit 1; export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-$(ls /usr/share/vulkan/icd.d/lvp*.json 2>/dev/null | head -1)}; S=${SIZE:-1600x900}
timeout ${LIMIT:-900} xvfb-run -a -s "-screen 0 ${S}x24" "${GODOT:-godot}" --path . --rendering-method forward_plus --audio-driver Dummy --resolution "$S" res://tools/diggings.tscn -- "$@" 2>&1 | grep -E "LOOK|SCRIPT ERROR|SHADER ERROR|^ERROR|at: .*res://" | sort | uniq -c | head -12
