#!/bin/sh
# Produce GitHub release assets without changing the installed game or publishing.
set -eu
cd "$(dirname "$0")/../.."
version=$(sed -n 's/^config\/version="\(.*\)"$/\1/p' project.godot)
test -n "$version"
engine=${GODOT:-godot}
runtime=${1:-/Applications/Lion Slayer.app}
work=$(mktemp -d)
trap 'rm -r "$work"' EXIT
app="$work/Lion Slayer.app"
zip="$work/Lion-Slayer-macOS.zip"
ditto "$runtime" "$app"
pack="$app/Contents/Resources/Lion Slayer.pck"
rm "$pack"
godot_step() {
    if ! "$engine" --headless --path . "$@" >"$work/export.log" 2>&1 ||
        grep -q 'ERROR:' "$work/export.log"; then
        cat "$work/export.log" >&2
        exit 1
    fi
}
godot_step --editor --import
godot_step --export-pack macOS "$pack"
test -s "$pack"
cp MUSIC_PLAN.md "$app/Contents/Resources/Music-Credits.md"
for key in CFBundleShortVersionString CFBundleVersion; do
    plutil -replace "$key" -string "$version" "$app/Contents/Info.plist"
done
tools/macos/install_nearby.sh "$app"
tools/macos/install_online.sh "$app"
tools/macos/install_updater.sh "$app"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
ditto -c -k --keepParent --norsrc "$app" "$zip"
xcrun swift tools/macos/SignUpdate.swift "$zip"
out="build/v$version"
mkdir -p "$out"
mv "$zip" "$zip.sig" "$out/"
echo "Ready for release v$version in $out"
