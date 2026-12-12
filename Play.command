#!/bin/sh
# Import from a fresh checkout before Godot resolves global script classes.
set -eu
cd "$(dirname "$0")"
engine=${GODOT:-godot}
if ! command -v "$engine" >/dev/null 2>&1; then
    if [ -x /Applications/Godot.app/Contents/MacOS/Godot ]; then
        engine=/Applications/Godot.app/Contents/MacOS/Godot
    else
        echo 'Install Godot 4.7.2 or set GODOT to its executable path.'
        echo 'For the ready-to-play Mac build, visit https://github.com/colinskiis/lionslayer/releases/latest'
        exit 1
    fi
fi
"$engine" --headless --path . --import
exec "$engine" --path . "$@"
