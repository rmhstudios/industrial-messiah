#!/usr/bin/env bash
# tool.sh NAME : loads a checker in the one version that everybody uses, looks at its checksum, and prints where it lies. Once per machine.
# To raise one: its version and both checksums here. CLAUDE.md names clippy's in native/rust-toolchain.toml.
set -euo pipefail; M="$1 $(uname -s)-$(uname -m)"; GH=https://github.com
case "$M" in
	"actionlint Linux-x86_64") U=$GH/rhysd/actionlint/releases/download/v1.7.12/actionlint_1.7.12_linux_amd64.tar.gz; S=8aca8db96f1b94770f1b0d72b6dddcb1ebb8123cb3712530b08cc387b349a3d8 ;;
	"actionlint Darwin-arm64") U=$GH/rhysd/actionlint/releases/download/v1.7.12/actionlint_1.7.12_darwin_arm64.tar.gz; S=aba9ced2dee8d27fecca3dc7feb1a7f9a52caefa1eb46f3271ea66b6e0e6953f ;;
	"ruff Linux-x86_64") U=$GH/astral-sh/ruff/releases/download/0.16.9/ruff-x86_64-unknown-linux-gnu.tar.gz; S=1bfbb819b5d4f9af501748862276b60e412d336034d99387691a4d4bce7a6f13 ;;
	"ruff Darwin-arm64") U=$GH/astral-sh/ruff/releases/download/0.16.9/ruff-aarch64-apple-darwin.tar.gz; S=33d35394499094cf6eb90f730dc82f11c0fab05d176378ae4f67de985ecc4146 ;;
	"shellcheck Linux-x86_64") U=$GH/koalaman/shellcheck/releases/download/v0.12.0/shellcheck-v0.12.0.linux.x86_64.tar.gz; S=11b3672390576d2dc9d7172d52d51a90f917100b07e0f840a1a96bcc6bc9294e ;;
	"shellcheck Darwin-arm64") U=$GH/koalaman/shellcheck/releases/download/v0.12.0/shellcheck-v0.12.0.darwin.aarch64.tar.gz; S=c014f7e5f766d68c9ce6f2cd322f8c2b7e531dc7ad7f008b30ec76b6d606a307 ;;
	*) echo "No $1 for this machine is known here" >&2; exit 1 ;;
esac
D=${XDG_CACHE_HOME:-$HOME/.cache}/messiah-tools/$S
if [ ! -x "$D/$1" ]; then
	T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; curl -fsSL --retry 5 -o "$T/a.tgz" "$U"
	[ "$( (sha256sum "$T/a.tgz" 2> /dev/null || shasum -a 256 "$T/a.tgz") | cut -d ' ' -f 1)" = "$S" ] || { echo "This is not the $1 we know: $U" >&2; exit 1; }
	mkdir "$T/a"; tar xzf "$T/a.tgz" -C "$T/a"; mkdir -p "$D"; find "$T/a" -type f -name "$1" -exec mv {} "$D/" \;
fi
echo "$D/$1"
