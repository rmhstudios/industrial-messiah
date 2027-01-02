#!/usr/bin/env bash
# tools/looks.sh OUT.png icons|hair|beard|robe|crown|light|trim|skin|hairc|face|any [close]   What a pilgrim can wear, side by side. icons: the small pictures the game shows, assets/ui/likeness.png
cd "$(dirname "$0")/.." || exit 1; export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-$(ls /usr/share/vulkan/icd.d/lvp*.json 2>/dev/null | head -1)}
timeout 200 xvfb-run -a -s "-screen 0 1600x900x24" "${GODOT:-godot}" --path . --rendering-method forward_plus --audio-driver Dummy --resolution 1600x900 -s tools/looks.gd -- "$@" 2>&1 | grep -E "LOOKS|ERROR|at: .*res:" | head -8
