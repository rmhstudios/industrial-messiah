#!/usr/bin/env bash
# The number a build gets (tools/ci/version.sh), where it goes (stamp.sh), and what release.sh does with it, with a stand-in for `gh`. Needs neither GitHub nor Godot.
set -uo pipefail; cd "$(dirname "$0")/.."; T=$(mktemp -d); R=0; trap 'rm -rf "$T"' EXIT; mkdir -p "$T/bin" "$T/up" "$T/game/tools" "$T/game/scripts"
cp -r tools/ci "$T/game/tools/"; cp scripts/news.gd scripts/data.gd "$T/game/scripts/"; cp project.godot "$T/game/"
cat > "$T/bin/gh" <<'G'
#!/usr/bin/env bash
echo "gh $*" >> "$T/said"
case "$*" in
	*releases\?per_page*) cat "$T/published" ;;
	*contents/scripts/news.gd*) cat "$T/news.was" ;;
	"release view"*isDraft*) grep -q "^$3 " "$T/there" 2> /dev/null || exit 1; sed -n "s/^$3 //p" "$T/there" ;;
	"release create"*) for f in "$@"; do f=${f%%#*}; [[ $f != out/* ]] || [ -s "$f" ] || { echo "$f is not there" >> "$T/said"; exit 1; }; done; [ "$3" = latest ] || cp notes.md "$T/notes" ;;
esac
G
chmod +x "$T/bin/gh"; export T PATH=$T/bin:$PATH GITHUB_REPOSITORY=o/r GITHUB_REF=refs/heads/main GITHUB_STEP_SUMMARY=/dev/null; cd "$T/game"
is() { if [ "$2" = "$3" ]; then echo "  ok   $1"; else echo "  FAIL $1: $2, not $3"; R=1; fi; }
source_() { sed -i.b -E "s/^const VERSION := \"[^\"]*\"/const VERSION := \"$1\"/" scripts/data.gd; }
number() { tools/ci/version.sh | tr '\n' ' '; }
news() { printf 'class_name News\nconst ALL := [\n'; [ -z "$1" ] || printf '\t["next", [\n\t\t["%s", ""],\n\t]],\n' "$1"; printf '\t["0.5.5", [\n\t\t["Old", ""],\n\t]],\n]\n'; }
printf 'v0.5.4\nv0.5.9\nv0.5.10\n' > "$T/published"; news "" > "$T/news.was"; news "" > scripts/news.gd
source_ 0.5.5;  is "one more than the newest, counted as numbers" "$(number)" "version=0.5.11 last=0.5.10 news=0.5.10 "
source_ 0.5.10; is "a number that is out already" "$(number)" "version=0.5.11 last=0.5.10 news=0.5.10 "
source_ 0.6.0;  is "a higher one that somebody chose" "$(number)" "version=0.6.0 last=0.5.10 news=0.5.10 "
is "a tag" "$(GITHUB_REF=refs/tags/v1.2.3 GITHUB_REF_NAME=v1.2.3 number)" "version=1.2.3 last=0.5.10 news=0.5.10 "
source_ 0.5.5; news Bread > scripts/news.gd; is "news for players" "$(number)" "version=0.5.11 last=0.5.10 news=0.5.11 "
news Bread > "$T/news.was"; is "nothing new since" "$(number)" "version=0.5.11 last=0.5.10 news=0.5.10 "
: > "$T/published"; is "the very first" "$(number)" "version=0.5.5 last= news=0.5.5 "
source_ x; tools/ci/version.sh > /dev/null 2>&1; is "no number at all" $? 1; source_ 0.5.5
tools/ci/stamp.sh 0.5.11 0.5.10 > /dev/null; is "stamped" "$(grep -hE '^const VERSION|^config/version|^	\["[0-9n]' scripts/data.gd project.godot scripts/news.gd | tr '\n' ' ')" 'const VERSION := "0.5.11" config/version="0.5.11" 	["0.5.10", [ 	["0.5.5", [ '
tools/ci/stamp.sh 0.5.11 "" > /dev/null 2>&1; is "not without both" $? 1

# The disk image: what goes in comes out again, read the way a Mac does. Empty stretches, dense ones and an end that is not a whole piece
python3 -I - "$PWD/tools/ci" "$T" <<'P'; is "a disk image gives back what went in" $? 0
import sys; sys.path.insert(0, sys.argv[1]); import os, plistlib, struct, zlib, dmg
raw = b"a garden" * 90000 + bytes(700000) + os.urandom(600000) + b"end"; raw += bytes(-len(raw) % 2048); a, b = sys.argv[2] + "/raw", sys.argv[2] + "/dmg"; open(a, "wb").write(raw); dmg.pack(a, b)
f = open(b, "rb").read(); k = f[-512:]; assert k[:4] == b"koly" and struct.unpack(">I", k[8:12])[0] == 512
length, = struct.unpack(">Q", k[32:40]); at, size = struct.unpack(">QQ", k[216:232]); assert at + size + 512 == len(f) and struct.unpack(">I", k[88:92])[0] == zlib.crc32(f[:length])
m = plistlib.loads(f[at:at + size])["resource-fork"]["blkx"][0]["Data"]; n, = struct.unpack(">I", m[200:204]); out, kinds = b"", set(); assert len(m) == 204 + 40 * n
for i in range(n):
    kind, _, first, many, where, long = struct.unpack(">IIQQQQ", m[204 + 40 * i:244 + 40 * i]); kinds.add(kind); assert first * 512 == len(out)
    out += {dmg.ZERO: lambda: bytes(many * 512), dmg.RAW: lambda: f[where:where + long], dmg.DEFLATED: lambda: zlib.decompress(f[where:where + long]), dmg.END: lambda: b""}[kind]()
assert out == raw and len(kinds) == 4 and struct.unpack(">Q", k[492:500])[0] * 512 == len(raw) and struct.unpack(">I", m[72:76])[0] == zlib.crc32(raw)
P

# release.sh, with builds of a few bytes
printf 'import shutil, sys\nif sys.argv[1] == "one": shutil.copy(sys.argv[2], sys.argv[3])\n' > tools/ci/pck.py; printf '#!/bin/sh\ncp "$1" "$2"\n' > tools/ci/dmg.sh; mkdir -p "$T/dist"
for f in windows/IndustrialMessiah.exe linux/IndustrialMessiah.x86_64 macos/IndustrialMessiah.zip; do mkdir -p "$T/dist/IndustrialMessiah-${f%/*}"; echo "$f" > "$T/dist/IndustrialMessiah-$f"; done
g() { git -c user.name=t -c user.email=t@t "$@"; }; printf 'dist\nout\npack\nnotes.*\n*.b\n' > .gitignore; ln -s "$T/dist" dist; g init -q -b main .; git add -A; g commit -qm one; g clone -q --bare . "$T/hub"; git -C "$T/hub" tag v0.5.10; git remote add origin "$T/hub"
export GITHUB_SHA=abc VERSION=0.5.11 LAST=0.5.10; go() { : > "$T/said"; tools/ci/release.sh > "$T/log" 2>&1 || { cat "$T/log"; echo "release.sh failed"; }; grep -oE 'gh release (create|delete|upload) [^ ]+' "$T/said" | cut -d' ' -f3- | tr '\n' ' '; }
mkdir docs; echo a > docs/a.txt; echo b > README.md; git add -A; g commit -qm words; is "words alone are not published" "$(go)" "delete latest create latest "
echo '# c' >> scripts/data.gd; git add -A; g commit -qm game; is "a change to the game is" "$(go)" "create v0.5.11 delete latest create latest "
is "with one file for each system" "$(grep -oE 'IndustrialMessiah-0.5.11[a-z.]+' <<< "$(grep 'create v' "$T/said")" | sort | tr '\n' ' ')" "IndustrialMessiah-0.5.11.dmg IndustrialMessiah-0.5.11.exe IndustrialMessiah-0.5.11.tar.gz "
is "and those that games look for" "$(grep -oE 'IndustrialMessiah-v0.5.11-[a-z.]+#' <<< "$(grep 'create v' "$T/said")" | sort | tr '\n' ' ')" "IndustrialMessiah-v0.5.11-linux.tar.gz# IndustrialMessiah-v0.5.11-macos.zip# IndustrialMessiah-v0.5.11-windows.exe# IndustrialMessiah-v0.5.11-windows.zip# "
is "the page links to them" "$(grep -c '](https://github.com/o/r/releases/download/v0.5.11/IndustrialMessiah-0.5.11\.' "$T/notes")" 3
echo "v0.5.11 false" > "$T/there"; is "a second run puts the files there anew" "$(go)" "upload v0.5.11 delete latest create latest "
echo "v0.5.11 true" > "$T/there"; is "what was stopped halfway is made anew" "$(go)" "delete v0.5.11 create v0.5.11 delete latest create latest "
mv "$T/hub" "$T/gone"; is "without the last version it stops" "$(go | tail -n 1)" "release.sh failed"
[ $R = 0 ] && echo "NUMBER OK"; exit $R
