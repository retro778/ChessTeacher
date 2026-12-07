# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Chess Teacher / מורה לשחמט: Hebrew/English chess school in FreeBASIC + SDL2 for Linux x86_64 and
Windows x86 (32-bit). Everything works offline except the opt-in "Play online" and the optional AI tutor. Do not switch to another primary language without asking the user.

Spec: `prompt.txt`. Plan/status: `docs/PLAN.md`, `docs/PROGRESS.md` (update the checklist and the
"Next steps" section at the end of every work session). The project lives in the GitHub repo retro778/ChessTeacher, made PUBLIC by the user (2026-11-30, confirmed
2026-12-07); push and release only there, never upload it anywhere else.
Do not modify `../ChessMaster` (the user's separate Beginner Chess app). Its server is used only as described
under "Online play" below.

## Build and test
- Linux: `./build.sh test` (fbc 1.20 at `~/fbdev/bin/fbc`, flags `-w all -gen gcc -O 2 -mt`; keep zero warnings).
- Single test: copy its `$FBC $FLAGS tests/test_x.bas ... -x tests/test_x` line from `build.sh`, run `./tests/test_x`
  (tests are plain programs using `Check`/`CheckEq` from `tests/testutil.bi`, printing "N passed, M failed").
  `test_ai` needs `python3 tests/fake_ai_server.py 18471 &` first; test_course skips its engine checks without
  an engine in `engines/` (Stockfish is not in git: copy it from the release archive).
- Windows 32-bit cross-build: `./build.sh win32` → `build/win32/` (fbc32.exe 1.10.1 under wine from `tools/`).
  Run tests there with `cd build/win32/tests && wine ./test_x.exe` (needs data/fonts copied next to the exe,
  `tests/data/*.txt` copied to `build/win32/tests/data`). Windows was only tested under wine.
- Visual check: `./chessteacher --screenshots DIR [WxH]` (BMP; convert with ImageMagick, then view). Uses DIR as data dir.
  Add `--uiscale N --textscale N` for large sizes; `DIR/audit.txt` lists cut text / offscreen widgets (keep it empty
  at default sizes). /tmp is a small tmpfs: delete the ~300 MB of BMPs after each run.
- Packages (attach only to GitHub releases of retro778/ChessTeacher): `./build.sh test && ./build.sh win32 && ./package.sh` → `dist/`
  (Linux tar.gz, Windows zip, `-server.tar.gz`). Version: `APP_VERSION` in `src/app.bi` (package.sh reads it);
  also bump `packaging/win32/README-Windows.txt`, `docs/RELEASE_NOTES.md`, README status, KNOWN_LIMITATIONS header.
  Release: tag `vX.Y.Z`, `gh release create` with the three archives (see earlier releases for the notes style).
- Screenshot audit: no `audit.txt` means a clean run. It catches cut text, not overlapping widgets, so look at
  the images too. At `--uiscale 160 --textscale 150` labels shortened with "..." are accepted (documented).
- Real window: find the id with `xdotool search --pid $(pgrep -x chessteacher)` — NOT by name: the user's
  browser may have a tab called "Chess Teacher ..." (never click into other windows). Quit with
  `kill -TERM $(pgrep -x chessteacher)`; never `pkill -f`/`pgrep -f` with a pattern that also appears in your
  own command line (it kills the calling shell; seen with the local server): find the pid with
  `ps -eo pid,args` and an exact match instead.
  **Before every click:** move the mouse, then check `xdotool getmouselocation --shell` - the WINDOW under
  the pointer must be the app's id. If another window (the user's browser!) covers the app, STOP: do not
  click, do not raise/activate the app over the user's windows; use the headless screenshot mode instead.
  `import -window W` shows the app's content even when it is covered, so screenshots do not prove it is visible.
  `xdotool mousemove --window W x y` then `mousedown 1`/`mouseup 1`; keys only reach it when focused
  (`windowactivate --sync W` then `xdotool key ctrl+q`). Use `--data <scratch dir>` for GUI tests.

## Architecture (big picture)
- **One program, one compile unit for the GUI:** `chessteacher.bas` `#include`s `src/app_common.bas`,
  `src/app_engine.bas`, `src/play_tutor.bas` and every `src/scr_*.bas` screen; the main loop dispatches on
  `gScreen` (`SCR_*` constants in `src/app.bi`) to each screen's `*_Frame()` sub. All other `src/*.bas`
  modules are separate compile units listed in `build.sh` (groups CORE, TEXT, ENG, LEARN, TOUR, AIM, APP);
  a new module must be added there (Linux and the `wfbc` win32 lines) **and** to `build.bat`.
- **GUI-free core vs. screens:** rules/game/pgn, course, tutor, progress, planner, analysis, famous,
  tournament, rating, ai/http/json/keystore, net/online have no UI and are what the tests link against. Screens only
  call them. Keep it that way so tests stay headless.
- **Rendering:** everything is drawn by our own code into a software `Canvas` (`gfx.bas`, `Cv_*`), text by
  our own TrueType rasterizer (`ttf.bas`) + UAX#9 bidi (`bidi.bas`) via `text.bas` (`Txt_*`);
  `platform.bas` only wraps SDL2 (window, input, `Plat_Present` uploads the canvas as a texture).
- **UI is immediate mode** (`ui.bas`): widgets are function calls each frame (`Ui_Button(id, ...)` returns
  clicked), state is keyed by the string id; scaling through `Ui_S()`; scroll areas are
  `Ui_ScrollBegin(id, x, y, w, h, contentH)` … `Ui_ScrollEnd()` (caller remembers contentH in a `Static`).
  Never `Exit Sub` between ScrollBegin/End (clip stack).
- **Headless screenshot mode** (`RunScreenshots` in `chessteacher.bas`) drives every screen with canned
  state in both languages; add new screens there so the layout audit covers them.
- **Engines are separate processes over UCI** (`proc.bas` pipes, `uci.bas`, managed in `app_engine.bas`):
  built-in `ctengine.bas` or Stockfish in `engines/`. `opponent.bas` turns levels/styles into engine settings.
- **Content is data, not code:** course modules `data/course/*.txt` (format: docs/COURSE_FORMAT.md),
  famous games `data/games/` (docs/GAMES_FORMAT.md), opening plans `data/openings/plans.txt`,
  opponents `data/opponents.txt`. `test_course` verifies course answers with Stockfish (`verify=best|sound`),
  so course edits must keep it passing; `tests/probe` and `tests/fen` help design positions.
- Run-time data (progress, settings, saves, backups) lives in the data dir (`App_DataDir()`:
  `~/.local/share/chess-teacher`, `%APPDATA%\ChessTeacher`, `userdata/` with `portable.txt`, or `--data DIR`);
  resources (data/, fonts/, engines/, lib/) are found next to the executable (`App_ResDir()`).

## Conventions / gotchas
- FreeBASIC is case-insensitive: names clash with keywords/functions (seen: `gotO`=GOTO, `inp`=INP,
  `sqR`=SQR, `base`). Var-len strings cannot be initialised in `Dim Shared`
  or `Static` (error 87). There is no `Choose()`; use `IIf`. `CUByte(255.5)` rounds to 256 → 0.
- Mixing Boolean function results with integer comparisons in AndAlso/OrElse gives warning 38: wrap with CBool().
- Multi-line macros (BLENDPX) cannot follow a single-line `If ... Then`.
- On win32, SDL headers pull in windows.bi: avoid Win32 names (MOD_SHIFT etc.; we use KM_SHIFT/KM_CTRL/KM_ALT).
- Only `src/rules.bas` decides legality. Engines/LLMs never do.
- All user-visible text comes from `data/lang/en.txt` + `he.txt` (same keys — `test_storage` checks parity,
  placeholders `{1}` and backtick balance). Chess notation inside sentences goes in backticks (LTR isolate).
  Symbols like "|<" in RTL UI need `Bidi_Iso()`; signed numbers too (`+2`).
- Layout: compute positions in LTR logic and mirror with `Ui_MirX(x, w, containerX, containerW)` when RTL.
  The chessboard itself and the move list are never mirrored.
- Online play (`net.bas`, `online.bas`, `scr_online.bas`; docs/ONLINE.md) uses the user's Beginner Chess
  server (shared lobby/accounts). Never change that server or `../ChessMaster`; test against a local copy
  (`CT_ONLINE_URL=ws://127.0.0.1:18765/chess/ws ./tests/test_online`); on the public server only the
  guest-only check (`CT_ONLINE_GUESTONLY=1`), rarely. Nothing may connect before the user opens Play online.
- Online client: `Online_Pump()` runs every frame on every screen (incoming challenges, game start).
  Live tests: `CT_ONLINE_URL=... ./tests/test_online` starts a `--peer` copy of itself as the opponent; the
  same `--peer` (with `CT_ONLINE_URL`) serves as a bot for GUI tests (joins a 3+0 quick match). Several server
  messages may be handled in one `Online_Update`, so tests check state, not only the event order.
  The server allows 5 `delete_account` per IP and hour (each full run uses 2): restart the local server.
- `server/` is an unchanged copy of the Beginner Chess server (Python; docs in `server/docs/`). Change it in
  Beginner Chess first and copy it here. Run its tests with a venv:
  `pip install -r server/requirements-test.txt`, then `python -m pytest -q -p no:cacheprovider` in `server/`;
  start it locally with `python -m beginnerchess_server --config <toml>` (port 18765 is what the docs use).
- Saves go through `Store_WriteChecked` / `Store_ReadChecked` (atomic + checksum + .bak).
- More name clashes: `exePath` (ExePath), `sgn` (Sgn), `cls` (CLS statement). FB threads have a tiny default stack: pass a stack size
  to ThreadCreate for recursive search (ctengine uses 32 MB).
- Console programs talking over pipes (engines): read stdin with crt `fgets` (FB `Line Input` fails on Windows
  pipes) and `fflush(stdout)` after Print (Windows buffers until exit).
- Engine work: UciEngine is polled each frame (EngMgr_Poll); never block the UI waiting for an engine.
  Engine moves must pass Mv_FromUCI before use. Engine docs/measurements: docs/ENGINE.md (tests/match).
