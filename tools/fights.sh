#!/usr/bin/env bash
# tools/fights.sh OUT_DIR [og|agag|nimrod|tubal_cain|veils|bound_angel|angel_beside_you ...]   The fights of the keeps as a player sees them, see tools/fights.gd. SIZE=1280x720
cd "$(dirname "$0")/.." || exit 1; export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-$(ls /opt/lavapipe/lvp_icd.json /usr/share/vulkan/icd.d/lvp*.json 2>/dev/null | head -1)}; S=${SIZE:-640x360}
timeout ${LIMIT:-900} xvfb-run -a -s "-screen 0 ${S}x24" "${GODOT:-godot}" --path . --rendering-method forward_plus --audio-driver Dummy --resolution "$S" --fixed-fps 30 res://tools/fights.tscn -- "$@" 2>&1 | tee "${LOG:-/dev/null}" | grep -E "SHOT|SCRIPT ERROR|SHADER ERROR|Parse Error|^ERROR|at: .*res://" | sort | uniq -c | head -30
