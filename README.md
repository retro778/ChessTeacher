# Chess Teacher / מורה לשחמט

A personal, offline chess teacher in FreeBASIC — Hebrew and English, from first moves to club level.
Personal project in a public GitHub repository (`retro778/ChessTeacher`). Code licence: MIT (`LICENSE`); bundled third-party parts keep their own licences (`docs/THIRD_PARTY.md`).

**Status:** version 0.10.0, all nine milestones of the plan done, plus live online play (shared with the Beginner Chess server; server code in `server/`, see `docs/ONLINE.md`) — a bilingual course with eight
modules (foundations to practical play, placement test, play-out exercises), eight famous games with
commentary and guess-the-move, daily training plans, games against the computer (10 levels, built-in
engine or Stockfish) with a teaching mode, game reports with engine analysis, tournaments with a local
training rating, two-player games with clocks, an analysis board, position setup, PGN/FEN, progress
tracking with backups, and an optional opt-in AI tutor. User guide: `docs/USER_GUIDE.md`
(Hebrew: `docs/USER_GUIDE.he.md`); what is not done or not tested: `docs/KNOWN_LIMITATIONS.md`.

## Packages

`./package.sh` (after `./build.sh` and `./build.sh win32`) writes `dist/ChessTeacher-VER-linux64.tar.gz`
and `dist/ChessTeacher-VER-win32.zip`: complete program folders with engines, fonts, data, the user
guides and the licences (`docs/THIRD_PARTY.md`). Linux: `chess-teacher.sh` starts it,
`install-desktop-entry.sh` adds a menu entry, `uninstall.sh` removes it (your data is kept).
Windows: `chessteacher.exe`; uninstall notes in `README-Windows.txt`. `dist/ChessTeacher-VER-server.tar.gz` holds the online server (`server/`, see `server/README.md`). The same archives are attached to the GitHub releases.

## Build — Linux x86_64 (MX Linux / Debian)

```sh
sudo apt install libsdl2-dev        # SDL2 runtime + link library (runtime package: libsdl2-2.0-0)
./build.sh                          # builds ./chessteacher and the tests
./build.sh test                     # also runs all tests
./chessteacher
```
Needs FreeBASIC ≥ 1.10 (`fbc` on PATH, or `FBC=/path/to/fbc ./build.sh`).
Audio is optional: `lib/libbass.so` next to the program (or `lib/linux64/libbass.so` copied to
`lib/libbass.so`); without it the program is silent. `CHESSTEACHER_NOSOUND=1` disables audio.

## Build — Windows x86 (32-bit)

* **On Windows:** install FreeBASIC (win32 package with `fbc32.exe`) and the SDL2 MinGW development
  package (`SDL2-devel-2.x-mingw.zip`), then run `build.bat` (see the variables at its top).
* **Cross-build from Linux (tested):** with the FreeBASIC 1.10.1 winlibs package and SDL2 mingw
  package extracted into `tools/`, run `./build.sh win32` (uses wine). Output: `build/win32/`.
  The script also builds `engines/ctengine.exe` and copies `data/`, `fonts/`, `SDL2.dll` and `bass.dll`
  next to `chessteacher.exe`, so `build/win32/` is a complete program folder.

The Windows build has been run under wine only, not yet on a real Windows PC.

## Engines

`./build.sh` also builds the built-in engine `engines/ctengine` (Windows: `engines/ctengine.exe`).
An external UCI engine (e.g. Stockfish) is found automatically in `engines/linux64/stockfish`,
`/usr/games/stockfish` or `/usr/bin/stockfish`, or chosen in Settings → Engine settings.
The Stockfish binaries are not in git (too large): take them from the release archives
(`engines/linux64/stockfish`, `engines/win32/*.exe`), download the official Linux build, or build
the 32-bit Windows ones with `tools/build_stockfish_win32.sh` (zig). The program works without them.
Details: `docs/ENGINE.md`. Match tool: `tests/match ENGINE_A ENGINE_B GAMES MS ["opts"] ["opts"]`.

## Data location

Settings, autosave and saved games: `~/.local/share/chess-teacher/` (Linux),
`%APPDATA%\ChessTeacher\` (Windows), or `userdata/` next to the program if a file `portable.txt`
exists there. Override with `--data DIR`.

## Testing aids

* `./chessteacher --screenshots DIR [WxH]` renders all main screens in both languages to BMP files
  (uses DIR as its data folder, never the real one).
* Tests: `tests/test_rules` (perft, special rules), `test_game` (draw rules, clocks, PGN),
  `test_bidi` (Unicode conformance), `test_storage` (atomic saves, recovery, translations),
  `test_text` (glyph coverage, wrapping, RTL alignment).

## Course content

Lessons are data files in `data/course/` (format: `docs/COURSE_FORMAT.md`); `tests/test_course`
checks every position and answer with the rules and an engine.

## Documents

`docs/PLAN.md` · `docs/PROGRESS.md` · `docs/DEPENDENCIES.md` · `docs/RULES.md` ·
`docs/ASSETS.md` · `docs/KNOWN_LIMITATIONS.md` · `docs/licenses/`
