#!/bin/sh
# Chess Teacher - makes the packages in dist/ (Linux, Windows, online server source); attach them to a GitHub release.
#   ./package.sh          Linux x86_64 tar.gz and Windows x86 zip
# Needs a finished ./build.sh and ./build.sh win32.
set -e
cd "$(dirname "$0")"
VER=$(sed -n 's/^Const APP_VERSION = "\(.*\)"/\1/p' src/app.bi)
OUT=dist
DOCS="README.md LICENSE docs/USER_GUIDE.md docs/USER_GUIDE.he.md docs/KNOWN_LIMITATIONS.md docs/RELEASE_NOTES.md docs/THIRD_PARTY.md docs/AI.md docs/ONLINE.md"
rm -rf dist/stage; mkdir -p "$OUT/stage"

# ---------------- Linux ----------------
L="$OUT/stage/ChessTeacher-$VER-linux64"
mkdir -p "$L/engines/linux64" "$L/lib/linux64" "$L/docs"
cp chessteacher "$L/"
cp engines/ctengine "$L/engines/"
cp engines/linux64/stockfish engines/linux64/Stockfish-COPYING.txt "$L/engines/linux64/"
cp lib/linux64/libbass.so "$L/lib/linux64/"
cp -r data fonts "$L/"
cp $DOCS "$L/docs/"; cp -r docs/licenses "$L/docs/"
cp packaging/linux/chess-teacher.sh packaging/linux/install-desktop-entry.sh packaging/linux/uninstall.sh "$L/"
chmod +x "$L/chessteacher" "$L/chess-teacher.sh" "$L/install-desktop-entry.sh" "$L/uninstall.sh" "$L/engines/ctengine" "$L/engines/linux64/stockfish"
tar -C "$OUT/stage" -czf "$OUT/ChessTeacher-$VER-linux64.tar.gz" "ChessTeacher-$VER-linux64"

# ---------------- Windows ----------------
W="$OUT/stage/ChessTeacher-$VER-win32"
B=build/win32
mkdir -p "$W/engines/win32" "$W/docs"
cp $B/chessteacher.exe $B/SDL2.dll $B/bass.dll "$W/"
cp $B/engines/ctengine.exe "$W/engines/"
cp engines/win32/*.exe engines/win32/Stockfish-COPYING.txt "$W/engines/win32/"
cp -r data fonts "$W/"
cp $DOCS "$W/docs/"; cp -r docs/licenses "$W/docs/"
cp packaging/win32/README-Windows.txt "$W/"
(cd "$OUT/stage" && rm -f "../ChessTeacher-$VER-win32.zip" && zip -qr9 "../ChessTeacher-$VER-win32.zip" "ChessTeacher-$VER-win32")

# ---------------- online server (source, separate archive) ----------------
SV="$OUT/stage/ChessTeacher-$VER-server"
mkdir -p "$SV"
cp -r server/. "$SV/"
find "$SV" -name __pycache__ -prune -exec rm -rf {} + ; rm -rf "$SV/.venv" "$SV/.pytest_cache"
find "$SV" -name "*.db" -delete
tar -C "$OUT/stage" -czf "$OUT/ChessTeacher-$VER-server.tar.gz" "ChessTeacher-$VER-server"

rm -rf dist/stage
ls -la "$OUT"/*.tar.gz "$OUT"/*.zip
echo "Packages are in $OUT/."
