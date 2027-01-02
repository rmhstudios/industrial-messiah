#!/usr/bin/env bash
# tools/serpent.sh OUT_PREFIX [shot ...]   The crooked serpent in each of the things it does, outside any fight. Shots are named in tools/serpent.gd. SIZE=1600x1000.
cd "$(dirname "$0")/.." || exit 1; export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-$(ls /usr/share/vulkan/icd.d/lvp*.json 2>/dev/null | head -1)}; S=${SIZE:-1600x1000}
timeout ${LIMIT:-550} xvfb-run -a -s "-screen 0 ${S}x24" "${GODOT:-godot}" --path . --rendering-method forward_plus --audio-driver Dummy --resolution "$S" res://tools/serpent.tscn -- "$@" 2>&1 | tee "${LOG:-/dev/null}" | grep -E "LOOK|SCRIPT ERROR|SHADER ERROR|Parse Error|^ERROR|at: .*res://" | sort | uniq -c | head -20
