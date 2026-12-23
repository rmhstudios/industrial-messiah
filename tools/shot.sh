#!/usr/bin/env bash
# tools/shot.sh OUT_DIR WxH NAME [NAME...]   Renders staged screenshots (software Vulkan works too). EXTRA="--set-fog true" adds flags.
cd "$(dirname "$0")/.."; O=$1; R=$2; shift 2; mkdir -p "$O"; export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-$(ls /usr/share/vulkan/icd.d/lvp*.json 2>/dev/null | head -1)}
printf '%s\n' "$@" | xargs -P "${JOBS:-2}" -I{} sh -c 'timeout ${LIMIT:-110} xvfb-run -a -s "-screen 0 '"$R"'x24" '"${GODOT:-godot}"' --path . --rendering-method forward_plus --audio-driver Dummy --resolution '"$R"' --fixed-fps 30 -- --shot {} --out '"$O"'/{}.png --preset 3 --set-scale 1.0 --set-upscaler 0 --set-aa 2 '"$EXTRA"' > '"$O"'/{}.log 2>&1; grep -hE "SHOT|SCRIPT ERROR|SHADER ERROR|^ERROR|at: .*res://" '"$O"'/{}.log | sort | uniq -c | head -${LINES_MAX:-8}'
