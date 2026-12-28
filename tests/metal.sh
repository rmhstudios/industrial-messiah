#!/usr/bin/env bash
# The stand-in for Apple's shader compiler (tools/ci/metal) with a pretend one behind it: what is known is copied, what is new, or has other flags, is
# compiled, and a mistake stays a mistake, told with its lines. What was packed without being compiled is found and told too. At last Godot itself runs "/usr/bin/xcrun" and must end up here, and nothing else it starts. Two seconds, on Linux.
set -euo pipefail; cd "$(dirname "$0")/.."; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; X=$PWD/tools/ci/metal/xcrun; export METAL_KEPT=$T/kept METAL_APPLE=$T/apple; mkdir "$T/kept"
cat > "$T/apple" <<'E2'
#!/bin/bash
echo "$*" >> "$METAL_KEPT/../calls"; for o; do :; done; s=${*: -3:1}
case "$3" in metal-dsymutil) [ ! -s "$o" ] || { cat "$o" > "$o.new"; echo stripped >> "$o.new"; mv "$o.new" "$o"; };; metal) ! grep -q WRONG "$s" || { echo "error: WRONG"; exit 1; }; ! grep -q BENT "$s" || { echo "$s:2:7: error: BENT"; exit 1; }; ! grep -q HOLLOW "$s" || { : > "$o"; exit 0; }; if grep -q SHY "$s" && [ ! -e "$METAL_KEPT/../shy" ]; then : > "$METAL_KEPT/../shy"; : > "$o"; exit 0; fi; { echo "made of"; cat "$s"; } > "$o";; *) echo "apple $*";; esac
E2
chmod +x "$T/apple"; F="-sdk macosx metal -O3 -Wno-unused-variable -Wno-uninitialized -Wno-unused-function -mtargetos=macos13.0"; bad=0
go() { local s=$T/$1.metal o=$T/$2.metallib; shift 2; rm -f "$T/calls" "$o"; "$X" "$@" -fmetal-math-mode=fast "$s" -o "$o" && "$X" -sdk macosx metal-dsymutil --remove-source "$o"; }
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
printf 'HOLLOW\n' > "$T/h.metal"; is "nothing made is a mistake too, after a second try" "$(go h 8 $F 2>&1 || echo failed) $(calls)" "Try 1 of 2: Apple's metal reports no mistake, and made nothing of h.metal
Try 2 of 2: Apple's metal reports no mistake, and made nothing of h.metal
failed 2"
printf 'SHY\n' > "$T/s.metal"; is "nothing made once: made the second time, and said" "$(go s 9 $F) $(tr '\n' ' ' < "$T/9.metallib")" "Try 1 of 2: Apple's metal reports no mistake, and made nothing of s.metal made of SHY stripped "
printf 'three\n' > "$T/c.metal"; : > "$T/open.metallib"; exec 8< "$T/open.metallib"; "$X" $F -fmetal-math-mode=fast "$T/c.metal" -o "$T/open.metallib"
is "it comes in the file that Godot has open" "$(tr '\n' ' ' <&8)" "made of three stripped "; exec 8<&-; is "nothing half done stays" "$(ls "$T/kept" | grep -c '\.')" 0
python3 - "$T/s" <<'E2'   # as Godot packs them: one compiled, one of which only the source is there
import hashlib, os, struct, sys
raw = lambda b: b'\x28\xb5\x2f\xfd\x20' + bytes([len(b)]) + struct.pack('<I', len(b) << 3 | 1)[:3] + b
def piece(stage, src, lib): z = raw(src+lib); return struct.pack('<4I', stage, len(z), 1, len(src+lib)) + z + b'\0'*(-len(z) % 4) + struct.pack('<4xI4x32s2I', stage, hashlib.sha256(src).digest(), len(src), len(lib))
os.makedirs(sys.argv[1]+'/A'); open(sys.argv[1]+'/A/b.metal.cache', 'wb').write(piece(0, b'good\n', b'MTLBxyz') + piece(1, b'one\nBENT\nthree\n', b''))
E2
if command -v zstd > /dev/null; then
	is "one with only its source is told" "$(python3 -I tools/ci/pck.py keep "$T/s" "$T/made" || echo failed) $(cat "$T"/made/bad/*i.metal | sed -n 2p)" "1 compiled pieces, 1 not compiled
  $(printf 'one\nBENT\nthree\n' | sha256sum | cut -d' ' -f1)i in A/b.metal.cache stage 1
failed BENT"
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
[ $bad = 0 ] && echo "METAL OK" || { echo "$O" | tail -5; echo "METAL FAILED"; exit 1; }
