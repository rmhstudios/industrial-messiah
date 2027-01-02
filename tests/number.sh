#!/usr/bin/env bash
# The number a build gets (tools/ci/version.sh), where it goes (stamp.sh), and what release.sh does with it, with a stand-in for `gh`. Needs neither GitHub nor Godot.
set -uo pipefail; cd "$(dirname "$0")/.."; T=$(mktemp -d); R=0; trap 'rm -rf "$T"' EXIT; mkdir -p "$T/bin" "$T/up" "$T/game/tools" "$T/game/scripts"
cp -r tools/ci "$T/game/tools/"; cp scripts/news.gd scripts/data.gd "$T/game/scripts/"; cp project.godot "$T/game/"
cat > "$T/bin/gh" <<'G'
#!/usr/bin/env bash
echo "gh $*" >> "$T/said"
case "$*" in
	*releases\?per_page*"select(.prerelease)"*) printf 'main-abcdef0\nmain-1234567\nbeta\n' ;;
	*releases\?per_page*) cat "$T/published" ;;
	*matching-refs*) cat "$T/tag" 2> /dev/null; exit 0 ;;
	*generate-notes*) cat "$T/merged" ;;
	"release view"*isDraft*) grep -q "^$3 " "$T/there" 2> /dev/null || exit 1; sed -n "s/^$3 //p" "$T/there" ;;
	"release create"*) for f in "$@"; do f=${f%%#*}; [[ $f != out/* ]] || [ -s "$f" ] || { echo "$f is not there" >> "$T/said"; exit 1; }; done; [[ $3 = main-* ]] || cp notes.md "$T/notes" ;;
esac
G
chmod +x "$T/bin/gh"; export T PATH=$T/bin:$PATH GITHUB_REPOSITORY=o/r GITHUB_REF=refs/heads/main GITHUB_STEP_SUMMARY=/dev/null; cd "$T/game"
is() { if [ "$2" = "$3" ]; then echo "  ok   $1"; else echo "  FAIL $1: $2, not $3"; R=1; fi; }
source_() { sed -i.b -E "s/^const VERSION := \"[^\"]*\"/const VERSION := \"$1\"/" scripts/data.gd; }
number() { tools/ci/version.sh | tr '\n' ' '; }
printf 'v0.5.4\nv0.5.9\nv0.5.10\n' > "$T/published"; printf 'class_name News\nconst ALL := [\n\t["0.5.5", [\n\t\t["Old", ""],\n\t]],\n]\n' > scripts/news.gd
source_ 0.5.5;  is "behind what is published, counted as numbers" "$(number)" "version=0.5.10 last=0.5.10 news=latest "
source_ 0.5.10; is "a number that is out already" "$(number)" "version=0.5.10 last=0.5.10 news=latest "
source_ 0.5.11; is "one that somebody raised" "$(number)" "version=0.5.11 last=0.5.10 news=0.5.11 "
: > "$T/published"; is "the very first" "$(number)" "version=0.5.11 last= news=0.5.11 "
source_ x; tools/ci/version.sh > /dev/null 2>&1; is "no number at all" $? 1; source_ 0.5.5
# The news: a repository whose tags hold more and more files in scripts/news/, and a shallow copy of it as in CI
G=(git -c user.name=t -c user.email=t@t -c commit.gpgsign=false -c tag.gpgsign=false -C "$T/repo"); git init -q "$T/repo"; "${G[@]}" config uploadpack.allowFilter true; mkdir -p "$T/repo/scripts" "$T/repo/scripts/news"; cp -r tools "$T/repo/"; cp project.godot "$T/repo/"; cp scripts/data.gd scripts/news.gd "$T/repo/scripts/"
save() { local i; rm -f "$T"/repo/scripts/news/*; touch "$T/repo/scripts/news/.gdignore"; for i in "${@:2}"; do printf '%s\nIt says "%s" \\ and\nmore.\n' "$i" "$i" > "$T/repo/scripts/news/$(tr A-Z a-z <<< "$i").txt"; done; "${G[@]}" add -A; "${G[@]}" commit -q --allow-empty -m "$1"; [ "$1" = main ] || "${G[@]}" tag "$1"; }
save v0.5.4 Never; save v0.5.6 Bread; save v0.5.7 Bread; save v0.5.10 Bread Wine Gone; save main Late Bread Wine Honey
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=protocol.file.allow GIT_CONFIG_VALUE_0=always   # git asks a folder for single files only if told to
sorted() { rm -rf "$T/copy"; git clone -q --depth 1 "file://$T/repo" "$T/copy"; "$T/copy/tools/ci/stamp.sh" "$@" > /dev/null && grep -oE '^	+\["[^"]+"' "$T/copy/scripts/news.gd" | tr -d '\t["' | tr '\n' ' '; }
is "news under the version they came with, late ones under the next" "$(sorted 0.5.11 0.5.11)" "0.5.11 Honey Late 0.5.10 Wine 0.5.6 Bread 0.5.5 Old "
is "stamped" "$(cd "$T/copy"; grep -hoE '^const VERSION := "[^"]*"|^config/(version|commit).*' scripts/data.gd project.godot | tr '\n' ' ')" "const VERSION := \"0.5.11\" config/version=\"0.5.11\" config/commit=\"$(c=${GITHUB_SHA:-$(git -C "$T/copy" rev-parse HEAD)}; echo "${c::9}")\" "
is "or the latest" "$(sorted 0.5.10 latest)" "latest Honey Late 0.5.10 Wine 0.5.6 Bread 0.5.5 Old "
is "word for word" "$(grep 'Honey' "$T/copy/scripts/news.gd")" '		["Honey", "It says \"Honey\" \\ and more."],'
save main Bread Wine; is "a version without news has no row" "$(sorted 0.5.11 0.5.11)" "0.5.10 Wine 0.5.6 Bread 0.5.5 Old "
save main; is "nor has an empty one" "$(sorted 0.5.11 0.5.11)" "0.5.5 Old "
sed -i.b 's/^const ALL := \[$/&~	["next", [~		["Map", "Of \\"old\\"."],~	]],/' "$T/repo/scripts/news.gd"; tr '~' '\n' < "$T/repo/scripts/news.gd" > "$T/n"; cp "$T/n" "$T/repo/scripts/news.gd"; rm "$T/repo/scripts/news.gd.b"; save v0.5.12 Bread; save main Bread Honey
is "the row next is sorted as well" "$(sorted 0.5.13 0.5.13)" "0.5.13 Honey 0.5.12 Map 0.5.6 Bread 0.5.5 Old "
check() { (cd "$T/repo" && python3 -I tools/ci/news.py check > /dev/null 2>&1); echo $?; }; save main Bread; is "a good file" "$(check)" 0; echo > "$T/repo/scripts/news/wine.txt"; is "one without a name" "$(check)" 1; rm "$T/repo/scripts/news/wine.txt"; echo Wine > "$T/repo/scripts/news/Red wine.txt"; is "one that is called oddly" "$(check)" 1
save main Bread; cp "$T/repo/scripts/news.gd" "$T/n"; for i in --help "" 0.5; do (cd "$T/repo" && python3 -I tools/ci/news.py "$i" > /dev/null 2>&1); is "it takes no '$i' for a version" "$? $(cmp "$T/n" "$T/repo/scripts/news.gd" && echo as it was)" "1 as it was"; done
sed -i.b 's/"0.5.5", \[$/"--help", [/' "$T/repo/scripts/news.gd"; is "nor a row that is called so" "$(check)" 1; cp "$T/n" "$T/repo/scripts/news.gd"; rm "$T/repo/scripts/news.gd.b"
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
    out += {dmg.DEFLATED: lambda: zlib.decompress(f[where:where + long]), dmg.END: lambda: b""}[kind]()
assert out == raw and kinds == {dmg.DEFLATED, dmg.END} and struct.unpack(">Q", k[492:500])[0] * 512 == len(raw) and struct.unpack(">I", m[72:76])[0] == zlib.crc32(raw)
P

# pack.sh and release.sh, with builds of a few bytes
printf 'import shutil, sys\nif sys.argv[1] == "one": shutil.copy(sys.argv[2], sys.argv[3])\n' > tools/ci/pck.py; printf '#!/bin/sh\ncp "$1" "$2"\n' > tools/ci/dmg.sh; mkdir -p "$T/dist"
for f in windows/IndustrialMessiah.exe linux/IndustrialMessiah.x86_64 macos/IndustrialMessiah.zip; do mkdir -p "$T/dist/IndustrialMessiah-${f%/*}"; echo "$f" > "$T/dist/IndustrialMessiah-$f"; done
python3 -I - "$T/dist" <<'E2'   # with a .pck in each as Godot makes it: two files, and zeros between them
import hashlib, struct, sys, zipfile
d = sys.argv[1]+'/IndustrialMessiah-'; files = [(b'res://a\0', b'bread'), (b'res://b\0', b'wine')]; body = b''; rows = struct.pack('<I', 2)
for n, x in files: rows += struct.pack('<I', len(n))+n+struct.pack('<2Q16sI', len(body), len(x), hashlib.md5(x).digest(), 0); body += x+bytes(-len(x) % 16)
pck = b'GDPC'+struct.pack('<5I2Q', 3, 4, 8, 0, 2, 112, 112+len(body))+bytes(72)+body+rows
open(d+'windows/IndustrialMessiah.exe', 'wb').write(b'program'+pck+struct.pack('<Q', len(pck))+b'GDPC'); open(d+'linux/IndustrialMessiah.pck', 'wb').write(pck)
with zipfile.ZipFile(d+'macos/IndustrialMessiah.zip', 'w', zipfile.ZIP_DEFLATED) as z: z.writestr('a.app/Contents/Resources/a.pck', pck+bytes(9 << 20)); z.writestr('a.app/Contents/MacOS/a', 'program')
E2
export GITHUB_SHA=abcdef012345 VERSION=0.5.10 LAST=0.5.10
cat > "$T/merged" <<'M'
## What's Changed
* Links are https://r.com/join/<code> by @a in https://github.com/o/r/pull/1
* 1. `x` *b* _i_ [l](u) \ &amp; @export by @me in it by @b in https://github.com/o/r/pull/2
* # Bread, 5-fold by @c[bot] in https://github.com/o/r/pull/3

## New Contributors
* @a_b_ made their first contribution in https://github.com/o/r/pull/1

**Full Changelog**: https://github.com/o/r/compare/v0.5.10...v0.5.11
M
go() { : > "$T/said"; { tools/ci/pack.sh && tools/ci/release.sh; } > "$T/log" 2>&1 || { cat "$T/log"; echo "release.sh failed"; }; grep -oE 'gh release (create|delete|upload) [^ ]+' "$T/said" | cut -d' ' -f3- | tr '\n' ' '; }
ln -s "$T/dist" dist; is "without a new number there is only the pre-release" "$(go)" "create main-abcdef0 delete main-1234567 "; is "which says so" "$(grep -c 'create main-abcdef0.*--prerelease' "$T/said")" 1
VERSION=0.5.11; is "a new number is published" "$(go)" "create v0.5.11 create main-abcdef0 delete main-1234567 "
is "with one file for each system" "$(grep -oE 'IndustrialMessiah-0.5.11[a-z.]+' <<< "$(grep 'create v' "$T/said")" | sort | tr '\n' ' ')" "IndustrialMessiah-0.5.11.dmg IndustrialMessiah-0.5.11.exe IndustrialMessiah-0.5.11.tar.gz "
is "and those that games look for" "$(grep -oE 'IndustrialMessiah-v0.5.11-[a-z.]+#' <<< "$(grep 'create v' "$T/said")" | grep -vE '(parts|tar)#' | sort | tr '\n' ' ')" "IndustrialMessiah-v0.5.11-linux.tar.gz# IndustrialMessiah-v0.5.11-macos.zip# IndustrialMessiah-v0.5.11-windows.exe# IndustrialMessiah-v0.5.11-windows.zip# "
is "and, for games that lack only a part of it, what each is made of" "$(grep -oE 'IndustrialMessiah-v0.5.11-[a-z.]+(parts|tar)#' <<< "$(grep 'create v' "$T/said")" | sort | tr '\n' ' ')" "IndustrialMessiah-v0.5.11-linux.tar# IndustrialMessiah-v0.5.11-linux.tar.parts# IndustrialMessiah-v0.5.11-macos.zip.parts# IndustrialMessiah-v0.5.11-windows.exe.parts# "
for f in windows.exe macos.zip linux.tar; do
	is "every piece of $f is where the list says" "$(python3 -I - "pack/$f" <<'E2'
import hashlib, sys
b = open(sys.argv[1], 'rb').read(); at = 0; seen = set()
for l in open(sys.argv[1]+'.parts'):
    m, n = l.split(); x = b[at:at+int(n)]; at += int(n); assert n != '0' and (not any(x) if m == '0' else hashlib.md5(x).hexdigest() == m), (at, l); seen.add(x)
print(at == len(b) and b'bread' in seen and b'wine' in seen)
E2
)" True; done
is "the page links to them" "$(grep -c '](https://github.com/o/r/releases/download/v0.5.11/IndustrialMessiah-0.5.11\.' "$T/notes")" 3
is "titles are plain text there" "$(grep '^\* .*/pull/[123]$' "$T/notes" | head -3)" '* Links are https\://r.com/join/\<code\> by @a in https://github.com/o/r/pull/1
* 1\. \`x\` \*b\* \_i\_ \[l\]\(u\) \\ \&amp; @&#8203;export by @&#8203;me in it by @b in https://github.com/o/r/pull/2
* \# Bread, 5-fold by @c[bot] in https://github.com/o/r/pull/3'
is "the rest of the list is as GitHub made it" "$(sed -n '/^## New/,$p' "$T/notes")" "$(sed -n '/^## New/,$p' "$T/merged")"
is "counted from the last number, and for the pre-release from this one" "$(grep -oE 'tag_name=[^ ]+ -f target_commitish=abcdef012345 -f previous_tag_name=[^ ]+' "$T/said" | tr '\n' ' ')" "tag_name=v0.5.11 -f target_commitish=abcdef012345 -f previous_tag_name=v0.5.10 tag_name=main-abcdef0 -f target_commitish=abcdef012345 -f previous_tag_name=v0.5.11 "
echo "v0.5.11 false" > "$T/there"; is "a second run leaves alone what is out" "$(go)" "create main-abcdef0 delete main-1234567 "
echo "v0.5.11 true" > "$T/there"; is "what was stopped halfway is made anew" "$(go)" "delete v0.5.11 create v0.5.11 create main-abcdef0 delete main-1234567 "
echo "v0.5.11 false" > "$T/there"; echo abcdef012345 > "$T/tag"; is "also once its tag is there" "$(go)" "create main-abcdef0 delete main-1234567 "
echo def > "$T/tag"; is "a tag on another commit is that number, and main leaves its files alone" "$(go)" "create main-abcdef0 delete main-1234567 "
rm "$T/there"; is "even before they are up" "$(go)" "create main-abcdef0 delete main-1234567 "
rm "$T/tag"
echo "main-abcdef0 false" > "$T/there"; is "a second run leaves the pre-release, too" "$(go)" "create v0.5.11 delete main-1234567 "; rm "$T/there"
LAST=""; is "the very first one, too" "$(go)" "create v0.5.11 create main-abcdef0 delete main-1234567 "
# built.sh: which earlier run has done the work. Run 1 has the builds, 2 only the tests, 3 failed, 4 is somebody else's workflow
cat > "$T/bin/gh" <<'G'
#!/usr/bin/env bash
case "$*" in
	*artifacts\?name=*) cat "$T/runs" ;;
	*runs/3/jobs*ci-passed*) echo 0 ;;
	*jobs*ci-passed*) echo 1 ;;
	*runs/1/artifacts*) echo 2 ;;
	*artifacts*) echo 1 ;;
	*runs/3\ *) echo failure ;;
	*runs/4\ *) echo foreign ;;
	*runs/*) echo success ;;
esac
G
built() { printf '%s\n' $1 > "$T/runs"; tools/ci/built.sh tree 0.5.11-latest ${2:-}; }
is "a run that has built and tested it" "$(built "2 1")" 1; is "one that has only tested it has no builds" "$(built 2)" ""; is "but its tests count" "$(built "3 2" tested)" 2
is "not those of one that failed" "$(built 3 tested)" ""; is "or of another workflow" "$(built 4 tested)" ""
[ $R = 0 ] && echo "NUMBER OK"; exit $R
