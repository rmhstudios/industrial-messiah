#!/usr/bin/env bash
# Builds the Rust core for Apple chips on Linux, no Mac and no Apple files needed: the linker only wants to know which
# system library a function lives in. "undefined symbol": the core uses a new system function, add it to mac_symbols.txt.
set -euo pipefail; cd "$(dirname "$0")/../.."; S=$(mktemp -d); trap 'rm -rf "$S"' EXIT; L=$S/usr/lib; F=$S/System/Library/Frameworks; mkdir -p "$L"
stub() { mkdir -p "$(dirname "$1")"; printf -- "--- !tapi-tbd\ntbd-version: 4\ntargets: [ arm64-macos ]\ninstall-name: '%s'\nexports:\n  - targets: [ arm64-macos ]\n    symbols: [ %s ]\n...\n" "$2" "$3" > "$1"; }
objc=$(grep -E '^_(objc|class|object|sel)_' tools/ci/mac_symbols.txt | paste -sd,); rest=$(grep -vE '^_(objc|class|object|sel)_' tools/ci/mac_symbols.txt | paste -sd,)
stub "$L/libobjc.tbd" /usr/lib/libobjc.A.dylib "$objc"; stub "$L/libiconv.tbd" /usr/lib/libiconv.2.dylib ""; for l in System c m; do stub "$L/lib$l.tbd" /usr/lib/libSystem.B.dylib "$rest"; done
stub "$F/Metal.framework/Metal.tbd" /System/Library/Frameworks/Metal.framework/Versions/A/Metal ""; stub "$F/Foundation.framework/Foundation.tbd" /System/Library/Frameworks/Foundation.framework/Versions/C/Foundation ""; stub "$F/CoreFoundation.framework/CoreFoundation.tbd" /System/Library/Frameworks/CoreFoundation.framework/Versions/A/CoreFoundation "_CFRelease"
# the microphone, native/src/mic.rs
stub "$F/AudioToolbox.framework/AudioToolbox.tbd" /System/Library/Frameworks/AudioToolbox.framework/Versions/A/AudioToolbox "_AudioQueueNewInput, _AudioQueueAllocateBuffer, _AudioQueueEnqueueBuffer, _AudioQueueSetProperty, _AudioQueueStart, _AudioQueueStop, _AudioQueueDispose"
stub "$F/CoreAudio.framework/CoreAudio.tbd" /System/Library/Frameworks/CoreAudio.framework/Versions/A/CoreAudio "_AudioObjectGetPropertyData"
stub "$F/AVFoundation.framework/AVFoundation.tbd" /System/Library/Frameworks/AVFoundation.framework/Versions/A/AVFoundation ""
cd native; rustup target add aarch64-apple-darwin   # to the version in rust-toolchain.toml: another one calls other system functions
ln -sfn "$S" target/mac_sdk 2>/dev/null || { mkdir -p target; ln -sfn "$S" target/mac_sdk; }
export SDKROOT=$S MACOSX_DEPLOYMENT_TARGET=13.0 CARGO_TARGET_AARCH64_APPLE_DARWIN_LINKER=rust-lld CARGO_TARGET_AARCH64_APPLE_DARWIN_RUSTFLAGS="-C linker-flavor=ld64.lld -C link-arg=-syslibroot -C link-arg=$PWD/target/mac_sdk"   # the same path every time, or cargo starts over
export CARGO_PROFILE_RELEASE_STRIP=true CARGO_PROFILE_RELEASE_SPLIT_DEBUGINFO=packed   # the table of lines goes into a .dSYM before the core is stripped, see tools/symbols.sh
command -v dsymutil > /dev/null || export CARGO_PROFILE_RELEASE_DEBUG=false   # of the package llvm
cargo build --release --locked --target aarch64-apple-darwin; mkdir -p bin; cp target/aarch64-apple-darwin/release/libmessiah_native.dylib bin/; rm -f target/mac_sdk; ls -la bin/libmessiah_native.dylib
