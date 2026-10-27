#!/bin/sh
# Removes the menu entry and icon. The program folder and your data are NOT deleted:
#   program: this folder (delete it yourself)
#   data:    ${XDG_DATA_HOME:-~/.local/share}/chess-teacher  (progress, saves, backups - keep or delete)
#   API keys (only if you used the AI tutor): remove "Chess Teacher" entries in your keyring (e.g. Seahorse)
D="${XDG_DATA_HOME:-$HOME/.local/share}"
rm -f "$D/applications/chess-teacher.desktop" "$D/icons/hicolor/256x256/apps/chess-teacher.png"
echo "Menu entry removed. Program folder: $(cd "$(dirname "$0")" && pwd)"
echo "Your data is still in $D/chess-teacher (delete it to remove all progress)."
