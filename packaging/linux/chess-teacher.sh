#!/bin/sh
# Starts Chess Teacher from the folder this script is in.
# Your data: ${XDG_DATA_HOME:-~/.local/share}/chess-teacher  (portable mode: an empty portable.txt here)
HERE="$(cd "$(dirname "$0")" && pwd)"
if ! ldconfig -p 2>/dev/null | grep -q 'libSDL2-2.0.so.0'; then
    echo "Chess Teacher needs SDL2: sudo apt install libsdl2-2.0-0" >&2
fi
exec "$HERE/chessteacher" "$@"
