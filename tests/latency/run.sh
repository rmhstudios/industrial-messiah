#!/bin/bash
# Low latency (native/src/swift.rs) against a pretend driver of each maker. Needs gcc and the Vulkan headers, which are in Godot's source:
#   tests/latency/run.sh GODOT_SOURCE/thirdparty/vulkan/include      about 20 s. Each line ends with what was wrong, "bad 0" is right.
set -e; cd "$(dirname "$0")"; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; P=$T/project; mkdir -p "$P/native/bin" "$T/layer"
gcc -shared -fPIC -O1 -w -I"$1" -o "$T/layer/libpretend.so" pretend.c
echo '{"file_format_version":"1.1.2","layer":{"name":"VK_LAYER_pretend","type":"GLOBAL","library_path":"'"$T"'/layer/libpretend.so","api_version":"1.3.0","implementation_version":"1","description":"pretend","functions":{"vkGetInstanceProcAddr":"pretend_gipa","vkGetDeviceProcAddr":"pretend_gdpa"}}}' > "$T/layer/pretend.json"
cp ../../native/bin/libmessiah_native.so "$P/native/bin/"; cp ../../native/messiah.gdextension "$P/native/"; cp show.txt "$P/show.gd"
printf 'config_version=5\n[application]\nconfig/name="mini"\nrun/main_scene="res://show.tscn"\n' > "$P/project.godot"
printf '[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://show.gd" id="1"]\n[node name="M" type="Node3D"]\nscript = ExtResource("1")\n' > "$P/show.tscn"
(cd "$P"; timeout 60 godot --headless --import >/dev/null 2>&1) || true   # the editor may abort while closing after a first import, its work is done by then
# NAME, what the line has to hold, then the situation: FLAG the setting is on, TRY the last start failed
# shellcheck disable=SC2163  # "$@" holds NAME=value pairs
one() { local n=$1 want=$2; shift 2; ( export XDG_DATA_HOME=$T/$n "$@"; U=$XDG_DATA_HOME/godot/app_userdata/mini; mkdir -p "$U"; [ -z "$FLAG" ] || touch "$U/swift"; [ -z "$TRY" ] || touch "$U/swift.try"
	export VK_ADD_LAYER_PATH=$T/layer VK_INSTANCE_LAYERS=VK_LAYER_pretend; timeout -k 3 40 xvfb-run -a -s "-screen 0 400x300x24" godot --path "$P" --audio-driver Dummy --resolution 320x180 > "$T/$n.log" 2>&1
	l=$(grep -E "^MAKER|^PRETEND" "$T/$n.log" | tr '\n' ' '); grep -qE "$want.* bad 0 " <<<"$l" && echo "ok    $n" || { echo "WRONG $n: $l"; touch "$T/wrong"; } ); }
one nvidia  "'NVIDIA'.*feature 1 swapchain 1 shown 71 sleeps 71 .*low 1 least 10000" PRETEND=nv FLAG=1 &
one amd     "'AMD'.*feature 1.*lag input 71 present 71 low 1 .*most 100" PRETEND=amd FLAG=1 &
one neither "''.*none" PRETEND=no FLAG=1 &
one refuses "''.*feature 0" PRETEND=nv PRETEND_NO=1 FLAG=1 & wait
one off     "'NVIDIA'.*sleeps 50 .*low 0" PRETEND=nv FLAG=1 OFFTEST=1 &
one failed  "''.*feature 0.*" PRETEND=nv FLAG=1 TRY=1 &
one unasked "''.*feature 0.*" PRETEND=nv & wait
[ ! -e "$T/wrong" ]
