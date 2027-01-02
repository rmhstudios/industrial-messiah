#!/usr/bin/env bash
# The stand-in for Apple's shader compiler (tools/ci/metal) with a pretend one behind it: what is known is copied, what is new, or has other flags, is
# compiled, and a mistake stays a mistake, told with its lines. What was packed without being compiled is found and told too. At last Godot itself runs "/usr/bin/xcrun" and must end up here, and nothing else it starts. And
# in an export with addons/mac_shaders Godot packs one piece at a time. Some ten seconds, on Linux.
set -euo pipefail; cd "$(dirname "$0")/.."; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; X=$PWD/tools/ci/metal/xcrun; export METAL_KEPT=$T/kept METAL_APPLE=$T/apple; mkdir "$T/kept"
cat > "$T/apple" <<'E2'
#!/bin/bash
echo "$*" >> "$METAL_KEPT/../calls"; for o; do :; done; s=${*: -3:1}
case "$3" in metal-dsymutil) [ ! -s "$o" ] || { cat "$o" > "$o.new"; echo stripped >> "$o.new"; mv "$o.new" "$o"; };; metal) ! grep -q WRONG "$s" || { echo "error: WRONG"; exit 1; }; ! grep -q BENT "$s" || { echo "$s:2:7: error: BENT"; exit 1; }; ! grep -q HOLLOW "$s" || { : > "$o"; exit 0; }; ! grep -q LONG "$s" || sleep 0.1; if grep -q RACING "$s"; then echo >> "$METAL_KEPT/../race"; for i in {1..100}; do [ $(wc -l < "$METAL_KEPT/../race") = 2 ] && break; sleep 0.02; done; echo "$$" > "$o"; exit 0; fi; ! grep -q MOVING "$s" || echo more >> "$s"; { echo "made of"; cat "$s"; } > "$o";; *) echo "apple $*";; esac
E2
chmod +x "$T/apple"; F="-sdk macosx metal -O3 -Wno-unused-variable -Wno-uninitialized -Wno-unused-function -mtargetos=macos13.0"; bad=0
go() { local s=$T/$1.metal o=$T/$2.metallib; shift 2; rm -rf "$T/calls" "$o" "$T/kept/names"; "$X" "$@" -fmetal-math-mode=fast "$s" -o "$o" && "$X" -sdk macosx metal-dsymutil --remove-source "$o"; }
is() { [ "$2" = "$3" ] && echo "ok    $1" || { echo "WRONG $1: '$2' and not '$3'"; bad=1; }; }
calls() { cat "$T/calls" 2> /dev/null | wc -l | tr -d ' '; }
printf 'one\n' > "$T/a.metal"; printf 'one\n' > "$T/b.metal"; printf 'WRONG\n' > "$T/w.metal"; printf 'two\n' > "$T/known.metal"; printf 'from before' > "$T/kept/$(sha256sum < "$T/known.metal" | cut -d' ' -f1)"
go a 1 $F; is "new: compiled and stripped" "$(tr '\n' ' ' < "$T/1.metallib")$(calls)" "made of one stripped 2"
go b 2 $F; is "the same source under another name: copied" "$(cmp "$T/1.metallib" "$T/2.metallib" && calls)" 0
go b 3 $F -fpreserve-invariance; is "the same source with places kept: compiled" "$(calls)" 2
go known 4 $F; is "known from an earlier build: copied" "$(cat "$T/4.metallib") $(calls)" "from before 0"
go known 5 ${F/13/14}; is "flags nobody knows: compiled, and said" "$(calls) $(wc -l < "$T/kept/other" | tr -d ' ')" "2 1"
is "a mistake is passed on" "$(go w 6 $F 2>&1 || echo failed)" "error: WRONG
failed"; go w 7 $F > /dev/null 2>&1 && bad=1; is "and not kept" "$(calls)" 1
printf 'HOLLOW\n' > "$T/h.metal"; is "nothing made is a mistake too" "$(go h 8 $F 2>&1 || echo failed) $(calls)" "Apple's compiler reports no mistake, and made nothing of h.metal
failed 2"
printf 'three\n' > "$T/c.metal"; : > "$T/open.metallib"; exec 8< "$T/open.metallib"; "$X" $F -fmetal-math-mode=fast "$T/c.metal" -o "$T/open.metallib"
is "it comes in the file that Godot has open" "$(tr '\n' ' ' <&8)" "made of three stripped "; exec 8<&-; is "a file that comes a second time is a mistake" "$("$X" $F -fmetal-math-mode=fast "$T/a.metal" -o "$T/open.metallib" || echo failed)" "Two pieces at once share the file open.metallib
failed"
printf 'MOVING\n' > "$T/m.metal"; is "a source that changes while it is compiled too, and it is not kept" "$(ls "$T/kept" | wc -l) $(go m 9 $F || echo failed) $(ls "$T/kept" | wc -l)" "$(ls "$T/kept" | wc -l) m.metal changed while it was compiled
failed $(ls "$T/kept" | wc -l)"
printf 'RACING\n' > "$T/r1.metal"; cp "$T/r1.metal" "$T/r2.metal"; for i in 1 2; do "$X" $F -fmetal-math-mode=fast "$T/r$i.metal" -o "$T/r$i.metallib" & done; wait
is "two at once of one source: both get the library that is kept" "$(cat "$T/race" | wc -l | tr -d ' ') made, $(cmp "$T/r1.metallib" "$T/r2.metallib" && cmp "$T/r1.metallib" "$T/kept/$(sha256sum < "$T/r1.metal" | cut -d' ' -f1)" && echo the same)" "2 made, the same"
# shellcheck disable=SC2010  # counts files the test made itself, their names are known
is "nothing half done stays" "$(ls "$T/kept" | grep -c '\.')" 0
python3 - "$T/s" <<'E2'   # as Godot packs them: compiled, only the source, cut short, and with the library of another
import hashlib, os, struct, sys
raw = lambda b: b'\x28\xb5\x2f\xfd\x20' + bytes([len(b)]) + struct.pack('<I', len(b) << 3 | 1)[:3] + b
def piece(stage, src, lib): z = raw(src+lib); return struct.pack('<4I', stage, len(z), 1, len(src+lib)) + z + b'\0'*(-len(z) % 4) + struct.pack('<4xI4x32s2I', stage, hashlib.sha256(src).digest(), len(src), len(lib))
os.makedirs(sys.argv[1]+'/A'); lib = lambda t: b'MTLB' + bytes(12) + struct.pack('<Q', 24+len(t)) + t
open(sys.argv[1]+'/A/b.metal.cache', 'wb').write(piece(0, b'good\n', lib(b'good')) + piece(1, b'one\nBENT\nthree\n', b'')); os.makedirs(sys.argv[1]+'2'); os.makedirs(sys.argv[1]+'3')
open(sys.argv[1]+'2/c.metal.cache', 'wb').write(piece(0, b'good\n', lib(b'good')) + piece(0, b'cut\n', lib(b'cutcut')[:-3])); open(sys.argv[1]+'3/d.metal.cache', 'wb').write(piece(0, b'good\n', lib(b'good')) + piece(0, b'good\n', lib(b'evil')))
E2
if command -v zstd > /dev/null; then
	is "one with only its source is told" "$(python3 -I tools/ci/pck.py keep "$T/s" "$T/made" || echo failed) $(cat "$T"/made/bad/*i.metal | sed -n 2p)" "1 compiled pieces, 1 not compiled
  $(printf 'one\nBENT\nthree\n' | sha256sum | cut -d' ' -f1)i in A/b.metal.cache stage 1
failed BENT"
	sum() { printf "$1" | sha256sum | cut -d' ' -f1; }
	is "a library cut short is told" "$(python3 -I tools/ci/pck.py keep "$T/s2" "$T/made2" || echo failed)" "1 compiled pieces, 1 not compiled
  $(sum 'cut\n') in c.metal.cache stage 0
failed"
	is "a library of another source is told, though one beside it is right" "$(python3 -I tools/ci/pck.py keep "$T/s3" "$T/made3" "$T/made2" || echo failed)" "1 compiled pieces, 1 not compiled
  $(sum 'good\n') in d.metal.cache stage 0, with a library not made of it
failed"
	is "nothing wrong, nothing told" "$(rm "$T/s2/c.metal.cache"; cp "$T/s3/d.metal.cache" "$T/s2/"; python3 -I tools/ci/pck.py keep "$T/s2" "$T/made4")" "1 compiled pieces, 0 not compiled"
else echo "skip  pck.py keep: no zstd here"; fi
printf 'one\nBENT\nthree\n' > "$T/bi.metal"; is "and why, with its lines" "$("$X" why "$T/bi.metal" | grep -v ^==)" "metal: exit code 1, 0 bytes
$T/bi.metal:2:7: error: BENT
-- line 2
1: one
2: BENT
3: three"
is "of one Apple says nothing about: the source" "$("$X" why "$T/h.metal" | tail -1 | base64 -d | gunzip)" HOLLOW
is "and what other settings make of it" "$("$X" why "$T/h.metal" | grep -c "^with -O[012]: exit code 0, 0 bytes")" 3
is "anything else goes to Apple" "$("$X" -sdk macosx codesign x)" "apple -sdk macosx codesign x"
mkdir "$T/p"; printf 'config_version=5\n' > "$T/p/project.godot"; gcc -shared -fPIC -O1 -Wall -Werror -o "$T/turn.so" tools/ci/metal/turn.c -ldl; rm -f "$T/g.metallib"
printf 'extends SceneTree\nfunc _init() -> void:\n\tvar o := []; var r := OS.execute("/usr/bin/xcrun", "%s -fmetal-math-mode=fast %s -o %s".split(" "), o, true); print("CODE ", r)\n\to = []; OS.execute("sh", ["-c", "echo other$LD_PRELOAD$DYLD_INSERT_LIBRARIES"], o, true); print(o); quit()\n' "$F" "$T/known.metal" "$T/g.metallib" > "$T/p/a.gd"
O=$(METAL_XCRUN=$X timeout 60 env LD_PRELOAD="$T/turn.so" "$(command -v "${GODOT:-godot}")" --headless --path "$T/p" -s a.gd 2>&1 || true)
is "Godot ends up here, only with that, and its shells load nothing" "$(cat "$T/g.metallib" 2> /dev/null) $(grep -c 'CODE 0' <<<"$O") $(grep -c '\["other\\\?n\?"\]\|\["other$' <<<"$O")" "from before 1 1"
# An export with addons/mac_shaders that packs 24 pieces the way Godot's shader baker does. They go to the stand-in one at a time
mkdir -p "$T/p/addons/x"; cp -R addons/mac_shaders "$T/p/addons/"; printf '[plugin]\nname="x"\ndescription=""\nauthor=""\nversion="1"\nscript="x.gd"\n' > "$T/p/addons/x/plugin.cfg"
printf '\n[editor_plugins]\nenabled=PackedStringArray("res://addons/mac_shaders/plugin.cfg", "res://addons/x/plugin.cfg")\n' >> "$T/p/project.godot"
printf '[preset.0]\nname="Linux"\nplatform="Linux"\nrunnable=true\nexport_filter="all_resources"\nexclude_filter="addons/*"\nexport_path=""\n[preset.0.options]\nbinary_format/architecture="x86_64"\n' > "$T/p/export_presets.cfg"
cat > "$T/p/addons/x/x.gd" <<'E2'
@tool
extends EditorPlugin
var _bake := Bake.new()
func _enter_tree() -> void: add_export_plugin(_bake)
func _exit_tree() -> void: remove_export_plugin(_bake)
class Bake extends EditorExportPlugin:
	var _ids: Array[int] = []
	func _get_name() -> String: return "Bake"
	func _get_customization_configuration_hash() -> int: return 1
	func _begin_customize_resources(_p: EditorExportPlatform, _f: PackedStringArray) -> bool:
		for i in 24: _ids.append(WorkerThreadPool.add_task(_one.bind(i)))
		return true
	func _customize_resource(_r: Resource, _p: String) -> Resource: return null
	func _one(i: int) -> void:
		var d := OS.get_environment("PIECES") + "/%d." % i; var f := FileAccess.open(d + "metal", FileAccess.WRITE); f.store_string("LONG %d\n" % i); f.close()
		OS.execute("/usr/bin/xcrun", PackedStringArray(Array(OS.get_environment("HOW").split(" ")) + ["-fmetal-math-mode=fast", d + "metal", "-o", d + "metallib"]), [], true)
	func _end_customize_resources() -> void:
		for i in _ids: WorkerThreadPool.wait_for_task_completion(i)
E2
rm -rf "$T/kept"; mkdir "$T/kept" "$T/one"
O=$(PIECES=$T/one HOW=$F METAL_XCRUN=$X timeout 60 env LD_PRELOAD="$T/turn.so" "$(command -v "${GODOT:-godot}")" --headless --path "$T/p" --export-pack Linux "$T/one.pck" 2>&1 || true)
n=$(grep -c '' "$T/kept/together" 2> /dev/null || true)
# shellcheck disable=SC2010  # counts files the test made itself, their names are known
is "Godot packs one piece at a time" "$(ls "$T/one" | grep -c metallib) made, ${n:-0} while another was at work, $(grep -c 'ONE THREAD' <<<"$O") said" "24 made, 0 while another was at work, 1 said"
[ $bad = 0 ] && echo "METAL OK" || { echo "$O" | tail -5; echo "METAL FAILED"; exit 1; }
