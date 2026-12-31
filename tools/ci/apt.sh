#!/usr/bin/env bash
# tools/ci/apt.sh PACKAGE ...: installs Ubuntu packages on a GitHub machine. Its nearby mirror sometimes stands still until the
# whole job is out of time, so loading gets three minutes, and the second try goes to Ubuntu's own server.
set -euo pipefail
root=${APT_ROOT:-/etc/apt}
load() {
	sudo timeout -k 10 "${APT_LIMIT:-90}" apt-get update -qq -o Acquire::http::Timeout=20 -o Acquire::Retries=1 \
		&& sudo timeout -k 10 "${APT_LIMIT:-90}" apt-get install -y -qq --download-only -o Acquire::http::Timeout=20 -o Acquire::Retries=1 "$@" > /dev/null
}
if ! load "$@"; then
	echo "The mirror did not answer in time. Once more, from archive.ubuntu.com." >&2
	grep -rsl azure.archive.ubuntu.com "$root" | xargs -r sudo sed -i 's/azure\.archive\.ubuntu\.com/archive.ubuntu.com/g' || true
	load "$@"
fi
# Only loading has a time limit: an installation cut off halfway would leave the machine broken.
sudo apt-get install -y -qq --no-download "$@" > /dev/null
