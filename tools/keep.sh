#!/usr/bin/env bash
# tools/keep.sh OUT_PREFIX [view ...]   A whole keep from its map, one picture for each view named in tools/keep.gd. RAW=1: under a roof the light stays as it is outside. KEEP=agag: another one than Og's. SIZE=1600x900
cd "$(dirname "$0")/.." || exit 1; export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-$(ls /usr/share/vulkan/icd.d/lvp*.json 2>/dev/null | head -1)}; S=${SIZE:-1600x1000}
timeout ${LIMIT:-900} xvfb-run -a -s "-screen 0 ${S}x24" "${GODOT:-godot}" --path . --rendering-method forward_plus --audio-driver Dummy --resolution "$S" res://tools/keep.tscn -- "$@" 2>&1 | grep -E "LOOK|SCRIPT ERROR|SHADER ERROR|^ERROR|at: .*res://" | sort | uniq -c | head -12
