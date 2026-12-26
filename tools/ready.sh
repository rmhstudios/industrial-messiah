#!/usr/bin/env bash
# Renews shaders/ready/ after a shader or a kind of material was added. Takes half a minute. See tools/ready.gd.
cd "$(dirname "$0")/.." && rm -f shaders/ready/* && timeout -k 5 170 xvfb-run -a -s "-screen 0 320x180x24" "${GODOT:-godot}" --path . --rendering-method forward_plus --audio-driver Dummy --resolution 320x180 -- --shot ready --ready --preset 1 2>&1 | grep -E "READY|ERROR"; ls shaders/ready | wc -l
