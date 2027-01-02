#!/usr/bin/env bash
# Builds the Rust core for Linux against the system library of Ubuntu 22.04, whatever this machine runs, so that it also
# starts on systems that are some years old. The image brings only the linker and that library, Rust comes from here.
set -euo pipefail; cd "$(dirname "$0")/../.."; OLDEST=2.35
IMAGE=buildpack-deps@sha256:222f1e60e65364f1cc494aedd1dee4ae0cf065d158d9f5e7aca0e72d1be82f2d   # jammy
(cd native; rustc --version); RUSTC=$(cd native && rustup which cargo); mkdir -p native/target native/bin ~/.cargo/registry
docker run --rm -u "$(id -u):$(id -g)" -e HOME="$HOME" -e PATH="$(dirname "$RUSTC"):/usr/bin:/bin" -v "$HOME:$HOME" -v "$PWD:$PWD" -w "$PWD/native" "$IMAGE" cargo build --release --locked
cp native/target/release/libmessiah_native.so native/bin/
NEED=$(objdump -T native/bin/libmessiah_native.so | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1); echo "Needs $NEED"
[ "$(printf '%s\n' "GLIBC_$OLDEST" "$NEED" | sort -V | tail -1)" = "GLIBC_$OLDEST" ] || { echo "It would not start on systems with GLIBC $OLDEST"; exit 1; }
