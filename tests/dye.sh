#!/usr/bin/env bash
# The dye reads exactly the nine by nine pixels in the middle of the window, at every size of window and interface, and never the ring
# round them. Needs a screen: takes the one there is, else xvfb, and software Vulkan where there is no card.
cd "$(dirname "$0")/.." || exit 1; export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-$(ls /usr/share/vulkan/icd.d/lvp*.json 2>/dev/null | head -1)}; [ -n "$VK_ICD_FILENAMES" ] || unset VK_ICD_FILENAMES
X=(); [ -n "$DISPLAY$WAYLAND_DISPLAY" ] || X=(xvfb-run -a -s "-screen 0 1600x1000x24")
O=$(timeout "${LIMIT:-200}" "${X[@]}" "${GODOT:-godot}" --path . --rendering-method forward_plus --audio-driver Dummy --resolution 640x360 -s tests/dye.gd 2>&1); R=$?
echo "$O" | grep -E '^  (ok|FAIL)|checks,|SCRIPT ERROR|at: .*res://'; echo "$O" | grep -q 'SCRIPT ERROR' && R=1; [ $R = 0 ] && echo "DYE OK" || echo "DYE FAILED"; exit $R
