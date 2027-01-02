#!/usr/bin/env bash
# tools/look.sh OUT.png NAME[:yaw[:pitch[:zoom[:pose[:height]]]]] ...   Models side by side under the game's own light. Takes seconds. SIZE=1600x900
cd "$(dirname "$0")/.." || exit 1; export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-$(ls /usr/share/vulkan/icd.d/lvp*.json 2>/dev/null | head -1)}; S=${SIZE:-1600x1000}
timeout 100 xvfb-run -a -s "-screen 0 ${S}x24" "${GODOT:-godot}" --path . --rendering-method forward_plus --audio-driver Dummy --resolution "$S" res://tools/look.tscn -- "$@" 2>&1 | grep -E "LOOK|SCRIPT ERROR|SHADER ERROR|^ERROR|at: .*res://" | sort | uniq -c | head -12
