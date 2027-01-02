#!/usr/bin/env bash
# What turns an address inside the Rust core, as a hard crash leaves it, back into a function and a line. Players get the core without any of that.
# tools/symbols.sh keep LIB                    after a build, in CI: LIB goes into native/bin as players get it, its table of lines into native/symbols
# tools/symbols.sh VERSION SYSTEM ADDRESS ...  which lines: tools/symbols.sh v0.6.4 windows 0x1a2b3c. A tag or a commit, windows, linux or mac, addresses counted from
#                                              the start of the core, as in "libmessiah_native.so(+0x1a2b3c)". Kept for 90 days. Needs gh and llvm
set -euo pipefail; cd "$(dirname "$0")/.."
if [ "${1:-}" = keep ]; then
	L=$2; S=native/symbols; rm -rf "$S"; mkdir -p "$S" native/bin; B=native/bin/$(basename "$L"); cp "$L" "$B"
	case $L in
		*.so) objcopy --only-keep-debug "$L" "$S/core"; strip --strip-all "$B";;
		*.dll) cp "$L" "$S/core"; cp "${L%.dll}.pdb" "$S";;
		*.dylib) cp "$L.dSYM/Contents/Resources/DWARF/$(basename "$L")" "$S/core";;
	esac; ls -la "$S" native/bin; exit
fi
[ $# -ge 3 ] || { sed -n 2,6p "$0"; exit 1; }
V=$1; N=$2; shift 2; D=$(mktemp -d); trap 'rm -rf "$D"' EXIT; git rev-parse -q --verify "$V^{commit}" > /dev/null || git fetch -q origin tag "$V"
# the same key as in .github/workflows/build.yml: a version whose core is as before has that one's table
K=$(git ls-tree -r "$V" native tools/ci | awk -F'\t' '$2 ~ /^native\// || $2 ~ /^tools\/ci\/mac_/ || $2 == "tools/ci/linux_core.sh"' | sed -E 's/^([0-9]+) blob ([0-9a-f]+)\t/\1 \2 0\t/' | git hash-object --stdin)
A=$(gh api "repos/rmhstudios/industrial-messiah/actions/artifacts?name=symbols-$N-$K" --jq '[.artifacts[]|select(.expired|not)][0].id // empty'); [ -n "$A" ] || { echo "No table is kept for the core of $V on $N (symbols-$N-$K)"; exit 1; }
gh api "repos/rmhstudios/industrial-messiah/actions/artifacts/$A/zip" > "$D/z.zip"; unzip -q "$D/z.zip" -d "$D/s"
llvm-symbolizer --relative-address --demangle --obj="$D/s/core" "$@"
