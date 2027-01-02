#!/usr/bin/env bash
# tools/scene.sh OUT_DIR [og_gate|og_wake|wakes|wakes:nimrod,tubal] [seconds ...]   Frames of an entrance scene and a sheet of them, see tools/scene.gd. SIZE=960x540
cd "$(dirname "$0")/.." || exit 1; export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-$(ls /opt/lavapipe/lvp_icd.json /usr/share/vulkan/icd.d/lvp*.json 2>/dev/null | head -1)}; S=${SIZE:-640x360}
timeout ${LIMIT:-900} xvfb-run -a -s "-screen 0 ${S}x24" "${GODOT:-godot}" --path . --rendering-method forward_plus --audio-driver Dummy --resolution "$S" --fixed-fps 30 res://tools/scene.tscn -- "$@" 2>&1 | grep -E "SHOT|SCRIPT ERROR|SHADER ERROR|^ERROR|at: .*res://" | sort | uniq -c | head -30
