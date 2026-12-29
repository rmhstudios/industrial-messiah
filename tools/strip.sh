#!/usr/bin/env bash
# tools/strip.sh OUT.png ACT WHO [first moment] [step] [near]   Six drawings of one movement, two views. ACT: idle walk run sneak light heavy block wind dodge stagger dead smite ...
# WHO: worker raider champion ..., worker:7 holds tool 7, see Figures. eyes or eyes:6: through your own.
cd "$(dirname "$0")/.."; export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-$(ls /usr/share/vulkan/icd.d/lvp*.json 2>/dev/null | head -1)}
timeout 100 xvfb-run -a -s "-screen 0 1600x900x24" "${GODOT:-godot}" --path . --rendering-method forward_plus --audio-driver Dummy --resolution 1600x900 -s tools/strip.gd -- "$@" 2>&1 | grep -E "STRIP|ERROR|at: .*res:" | head -8
