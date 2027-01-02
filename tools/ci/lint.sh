#!/usr/bin/env bash
# Checks .github/workflows with actionlint: names of jobs, steps and outputs, expressions, events. What is wrong there else shows only once the workflow runs, and in publish.yml that is after the merge.
set -euo pipefail; cd "$(dirname "$0")/../.."; V=1.7.12; D=${XDG_CACHE_HOME:-$HOME/.cache}/actionlint-$V
case "$(uname -s)-$(uname -m)" in
	Linux-x86_64) N=linux_amd64; S=8aca8db96f1b94770f1b0d72b6dddcb1ebb8123cb3712530b08cc387b349a3d8 ;;
	Darwin-arm64) N=darwin_arm64; S=aba9ced2dee8d27fecca3dc7feb1a7f9a52caefa1eb46f3271ea66b6e0e6953f ;;
	*) echo "No actionlint for this machine is known here"; exit 1 ;;
esac
if [ ! -x "$D/actionlint" ]; then
	T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
	curl -fsSL --retry 5 -o "$T/a.tgz" "https://github.com/rhysd/actionlint/releases/download/v$V/actionlint_${V}_$N.tar.gz"
	[ "$( (sha256sum "$T/a.tgz" 2> /dev/null || shasum -a 256 "$T/a.tgz") | cut -d ' ' -f 1)" = "$S" ] || { echo "This is not the actionlint we know"; exit 1; }
	mkdir -p "$D"; tar xzf "$T/a.tgz" -C "$T" actionlint; mv "$T/actionlint" "$D/"
fi
"$D/actionlint" -shellcheck= -pyflakes= && echo "workflows ok"
