#!/bin/sh
# Run the practice arena under its own Godot application name and save directory.
set -eu
cd "$(dirname "$0")"
engine=${GODOT:-godot}
if ! command -v "$engine" >/dev/null 2>&1; then
    engine=/Applications/Godot.app/Contents/MacOS/Godot
fi
if [ ! -f .godot/global_script_class_cache.cfg ]; then
    "$engine" --headless --path . --import
fi
arena=$(mktemp -d "${TMPDIR:-/tmp}/lion-tiger.XXXXXXXX")
trap 'rm -rf "$arena"' EXIT
for folder in assets scripts scenes tools .godot; do
    ln -s "$PWD/$folder" "$arena/$folder"
done
sed 's/^config\/name=.*/config\/name="Lion Slayer Tiger Practice"/' project.godot > "$arena/project.godot"
script=tiger_demo
if [ "${1:-}" = "--verify" ]; then
    shift
    script=verify_tiger
    set -- --fixed-fps 60 --audio-driver Dummy "$@"
fi
"$engine" --path "$arena" --script "res://tools/$script.gd" "$@"
