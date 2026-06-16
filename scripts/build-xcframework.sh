#!/usr/bin/env bash
#
# Build OpaqueSwift.xcframework from the Rust crate and regenerate the committed Swift wrapper.
#
# Pipeline: cross-compile staticlibs → lipo the per-platform simulator/universal slices →
# generate the UniFFI Swift bindings (library mode) → assemble an XCFramework → zip + checksum.
#
# Requires: Rust + the Apple targets below, and Xcode (xcodebuild, lipo). Run on macOS.
#   rustup target add aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios \
#       aarch64-apple-darwin x86_64-apple-darwin
#
# tvOS is deferred: its targets are Tier 3 (no rustup prebuilt std) and need
# `cargo +nightly -Z build-std`. Add aarch64-apple-tvos / -tvos-sim / x86_64-apple-tvos slices
# here (and re-add .tvOS to Package.swift) when ready.
#
set -euo pipefail
cd "$(dirname "$0")/.."

CRATE=opaque_swift
LIB="lib${CRATE}.a"
T=target
XCF="OpaqueSwift.xcframework"
GEN="Sources/OpaqueSwift"          # committed Swift wrapper
HEADERS="$T/headers"               # FFI header + module.modulemap, shared by every slice

# --- 1. Cross-compile the staticlib for every Apple slice ---------------------------------
TARGETS=(
  aarch64-apple-ios
  aarch64-apple-ios-sim x86_64-apple-ios
  aarch64-apple-darwin  x86_64-apple-darwin
)
for t in "${TARGETS[@]}"; do
  echo ">> cargo build --release --target $t"
  cargo build --release --lib --target "$t"
done

# --- 2. lipo the multi-arch slices (simulators + macOS) -----------------------------------
mkdir -p "$T/ios-sim-universal" "$T/macos-universal"
lipo -create "$T/aarch64-apple-ios-sim/release/$LIB" "$T/x86_64-apple-ios/release/$LIB"   -output "$T/ios-sim-universal/$LIB"
lipo -create "$T/aarch64-apple-darwin/release/$LIB"  "$T/x86_64-apple-darwin/release/$LIB" -output "$T/macos-universal/$LIB"

# --- 3. Generate Swift bindings (library mode) from the device staticlib ------------------
TMPGEN="$(mktemp -d)"
cargo run --bin uniffi-bindgen -- generate \
  --library "$T/aarch64-apple-ios/release/$LIB" \
  --language swift --out-dir "$TMPGEN"

# The .swift wrapper is committed into the SPM source target...
mkdir -p "$GEN"
cp "$TMPGEN/${CRATE}.swift" "$GEN/${CRATE}.swift"

# ...the C header + modulemap go into the binary framework. UniFFI emits
# `${CRATE}FFI.modulemap`; xcodebuild expects it named `module.modulemap`.
rm -rf "$HEADERS"; mkdir -p "$HEADERS"
cp "$TMPGEN/${CRATE}FFI.h" "$HEADERS/"
cp "$TMPGEN/${CRATE}FFI.modulemap" "$HEADERS/module.modulemap"

# --- 4. Assemble the XCFramework ----------------------------------------------------------
rm -rf "$XCF"
xcodebuild -create-xcframework \
  -library "$T/aarch64-apple-ios/release/$LIB"   -headers "$HEADERS" \
  -library "$T/ios-sim-universal/$LIB"           -headers "$HEADERS" \
  -library "$T/macos-universal/$LIB"             -headers "$HEADERS" \
  -output "$XCF"

# --- 5. Zip + checksum (for url+checksum binaryTarget on release) -------------------------
rm -f "$XCF.zip"
zip -r -q "$XCF.zip" "$XCF"
echo
echo "Built $XCF"
echo "swift package checksum: $(swift package compute-checksum "$XCF.zip" 2>/dev/null || shasum -a 256 "$XCF.zip" | cut -d' ' -f1)"
