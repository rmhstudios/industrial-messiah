#!/usr/bin/env bash
# Builds the Rust extension for this machine into native/bin.
set -euo pipefail; cd "$(dirname "$0")/../native"; cargo build --release "$@"; mkdir -p bin
for f in target/release/libmessiah_native.so target/release/messiah_native.dll target/release/libmessiah_native.dylib; do [ -f "$f" ] && cp "$f" bin/ || true; done; ls -la bin
