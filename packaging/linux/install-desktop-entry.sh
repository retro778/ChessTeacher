#!/bin/sh
# Adds Chess Teacher to the application menu of the current user (no root, nothing outside $HOME).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
APPS="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
ICONS="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/256x256/apps"
mkdir -p "$APPS" "$ICONS"
cp "$HERE/data/icon.png" "$ICONS/chess-teacher.png"
cat > "$APPS/chess-teacher.desktop" <<DESK
[Desktop Entry]
Type=Application
Name=Chess Teacher
Name[he]=מורה לשחמט
Comment=Learn chess step by step
Comment[he]=לימוד שחמט צעד אחר צעד
Exec="$HERE/chess-teacher.sh"
Path=$HERE
Icon=chess-teacher
Terminal=false
Categories=Game;BoardGame;
DESK
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APPS" 2>/dev/null || true
echo "Menu entry added: $APPS/chess-teacher.desktop"
