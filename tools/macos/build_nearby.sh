#!/bin/sh
# Build a universal helper before signing the containing app.
set -eu
out=${1:?Specify output executable path}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for cpu in arm64 x86_64; do
    xcrun swiftc -O -target "$cpu-apple-macos12.0" "$(dirname "$0")/Nearby.swift" -o "$tmp/$cpu"
done
lipo -create "$tmp/arm64" "$tmp/x86_64" -output "$out"
codesign --force -s - --timestamp=none "$out"
