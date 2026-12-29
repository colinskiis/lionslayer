#!/bin/sh
# Preview all acts and heroes outside the player's profiles.
set -eu
cd "$(dirname "$0")"
engine=${GODOT:-godot}
if [ -z "${GODOT:-}" ] && [ -x playtest/ivory126/bin/godot ]; then
    engine="$PWD/playtest/ivory126/bin/godot"
elif ! command -v "$engine" >/dev/null 2>&1; then
    engine=/Applications/Godot.app/Contents/MacOS/Godot
fi
if [ ! -f .godot/global_script_class_cache.cfg ]; then
    "$engine" --headless --path . --import
fi
arena=$(mktemp -d "${TMPDIR:-/tmp}/lion-market.XXXXXXXX")
trap 'rm -rf "$arena"' EXIT
for folder in assets scripts scenes tools .godot; do
    ln -s "$PWD/$folder" "$arena/$folder"
done
sed 's/^config\/name=.*/config\/name="Lion Slayer Market Preview"/' project.godot > "$arena/project.godot"
if [ "${1:-}" = "--verify" ]; then
    mkdir -p "$PWD/playtest/polish"
    export LION_MARKET_VERIFY="$PWD/playtest/polish"
fi
"$engine" --path "$arena" --script res://tools/market_demo.gd
