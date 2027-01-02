#!/usr/bin/env bash
# tools/levels.sh OUT.png [MODEL,MODEL..] [METRES,METRES..]   Plants as they look at each distance at 1080p, enlarged: above with every piece, below as the game
# draws them. A model that has a plain one for the distance (forts/pison_wall): that one below. Says how many triangles each is and how much of the picture differs. Takes seconds. REACH=0.6 as on a lower setting
cd "$(dirname "$0")/.." || exit 1; export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-$(ls /usr/share/vulkan/icd.d/lvp*.json 2>/dev/null | head -1)}; S=${SIZE:-1600x900}
timeout 100 xvfb-run -a -s "-screen 0 ${S}x24" "${GODOT:-godot}" --path . --rendering-method forward_plus --audio-driver Dummy --resolution "$S" res://tools/levels.tscn -- "$@" 2>&1 | grep -E "LEVELS|SCRIPT ERROR|SHADER ERROR|^ERROR|at: .*res://" | uniq | head -40
