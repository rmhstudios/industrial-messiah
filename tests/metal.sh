#!/usr/bin/env bash
# The stand-in for Apple's shader compiler (tools/ci/metal/metal) with a pretend one behind it: what is known is copied, what is new, or has other
# flags, is compiled, and a mistake stays a mistake. A second, runs anywhere.
set -euo pipefail; cd "$(dirname "$0")/.."; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; export METAL_KEPT=$T/kept METAL_XCRUN=$T/xcrun TOOLCHAINS=x; mkdir "$T/kept" "$T/bin"
cp tools/ci/metal/metal "$T/bin/metal"; cp tools/ci/metal/metal "$T/bin/metal-dsymutil"
cat > "$T/xcrun" <<'X'
#!/bin/bash
echo "$*" >> "$METAL_KEPT/../calls"; [ -z "${TOOLCHAINS:-}" ] || exit 9; for o; do :; done
case "$3" in metal-dsymutil) echo stripped >> "$o";; metal) for s; do case "$s" in *.metal) break;; esac; done; [ ! -f "$s" ] || ! grep -q WRONG "$s" || { echo "error: WRONG"; exit 1; }; [ "$o" = - ] && cat || { echo "made of"; cat "$s"; } > "$o";; esac
X
chmod +x "$T/xcrun"; F="-O3 -Wno-unused-variable -Wno-uninitialized -Wno-unused-function -mtargetos=macos13.0"; bad=0
go() { local s=$T/$1.metal o=$T/$2.metallib; shift 2; rm -f "$T/calls" "$o"; "$T/bin/metal" "$@" -fmetal-math-mode=fast "$s" -o "$o" && "$T/bin/metal-dsymutil" --remove-source "$o"; }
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
is "a question about the compiler goes through" "$(echo hello | "$T/bin/metal" -E -dM -x metal -)" hello
[ $bad = 0 ] && echo "METAL OK" || { echo "METAL FAILED"; exit 1; }
