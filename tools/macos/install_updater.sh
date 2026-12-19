#!/bin/sh
# Add the signed update helper before signing the game bundle.
set -eu
app=${1:?Specify an exported Lion Slayer.app}
dir=$(dirname "$0")
plist="$app/Contents/Info.plist"
test "$(plutil -extract CFBundleIdentifier raw "$plist")" = com.colinmacleod.lionslayer
out="$app/Contents/MacOS/LionUpdater"
tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT
for cpu in arm64 x86_64; do
    xcrun swiftc -parse-as-library -O -target "$cpu-apple-macos12.0" "$dir/Updater.swift" -o "$tmp/$cpu"
done
lipo -create "$tmp/arm64" "$tmp/x86_64" -output "$out"
codesign --force -s - --timestamp=none "$out"
plutil -replace LionUpdateKey -string "$(cat "$dir/update.pub")" "$plist"
