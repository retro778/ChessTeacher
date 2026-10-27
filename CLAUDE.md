# Chess Teacher — notes for Claude Code

Spec: `prompt.txt`. Plan/status: `docs/PLAN.md`, `docs/PROGRESS.md` (update the checklist and the
"Next steps" section at the end of every work session). Private project: lives in the PRIVATE GitHub repo retro778/ChessTeacher (user-authorised 2026-10-27);
never make it public or upload anywhere else.
Do not modify `../ChessMaster` (the user's separate Beginner Chess app) or contact its server.

## Build and test
- Linux: `./build.sh test` (fbc 1.20 at `~/fbdev/bin/fbc`, flags `-w all -gen gcc -O 2 -mt`; keep zero warnings).
- Windows 32-bit cross-build: `./build.sh win32` → `build/win32/` (fbc32.exe 1.10.1 under wine from `tools/`).
  Run tests there with `cd build/win32/tests && wine ./test_x.exe` (needs data/fonts copied next to the exe,
  `tests/data/*.txt` copied to `build/win32/tests/data`). Windows was only tested under wine.
- Visual check: `./chessteacher --screenshots DIR [WxH]` (BMP; convert with ImageMagick, then view). Uses DIR as data dir.
  Add `--uiscale N --textscale N` for large sizes; `DIR/audit.txt` lists cut text / offscreen widgets (keep it empty
  at default sizes). /tmp is a small tmpfs: delete the ~300 MB of BMPs after each run.
- Packages (private, never upload): `./build.sh test && ./build.sh win32 && ./package.sh` → `dist/`.
- Real window: find the id with `xdotool search --pid $(pgrep -x chessteacher)` — NOT by name: the user's
  browser may have a tab called "Chess Teacher ..." (never click into other windows). Quit with
  `kill -TERM $(pgrep -x chessteacher)`; never `pkill -f chessteacher` (it matches the calling shell).
  **Before every click:** move the mouse, then check `xdotool getmouselocation --shell` - the WINDOW under
  the pointer must be the app's id. If another window (the user's browser!) covers the app, STOP: do not
  click, do not raise/activate the app over the user's windows; use the headless screenshot mode instead.
  `import -window W` shows the app's content even when it is covered, so screenshots do not prove it is visible.
  `xdotool mousemove --window W x y` then `mousedown 1`/`mouseup 1`; keys only reach it when focused
  (`windowactivate --sync W` then `xdotool key ctrl+q`). Use `--data <scratch dir>` for GUI tests.

## Conventions / gotchas
- FreeBASIC is case-insensitive: names clash with keywords/functions (seen: `gotO`=GOTO, `inp`=INP,
  `sqR`=SQR, `base`). Var-len strings cannot be initialised in `Dim Shared`. `CUByte(255.5)` rounds to 256 → 0.
- Mixing Boolean function results with integer comparisons in AndAlso/OrElse gives warning 38: wrap with CBool().
- Multi-line macros (BLENDPX) cannot follow a single-line `If ... Then`.
- On win32, SDL headers pull in windows.bi: avoid Win32 names (MOD_SHIFT etc.; we use KM_SHIFT/KM_CTRL/KM_ALT).
- Only `src/rules.bas` decides legality. Engines/LLMs never do.
- All user-visible text comes from `data/lang/en.txt` + `he.txt` (same keys — `test_storage` checks parity,
  placeholders `{1}` and backtick balance). Chess notation inside sentences goes in backticks (LTR isolate).
  Symbols like "|<" in RTL UI need `Bidi_Iso()`; signed numbers too (`+2`).
- Layout: compute positions in LTR logic and mirror with `Ui_MirX(x, w, containerX, containerW)` when RTL.
  The chessboard itself and the move list are never mirrored.
- Saves go through `Store_WriteChecked` / `Store_ReadChecked` (atomic + checksum + .bak).
- More name clashes: `exePath` (ExePath), `sgn` (Sgn), `cls` (CLS statement). FB threads have a tiny default stack: pass a stack size
  to ThreadCreate for recursive search (ctengine uses 32 MB).
- Console programs talking over pipes (engines): read stdin with crt `fgets` (FB `Line Input` fails on Windows
  pipes) and `fflush(stdout)` after Print (Windows buffers until exit).
- Engine work: UciEngine is polled each frame (EngMgr_Poll); never block the UI waiting for an engine.
  Engine moves must pass Mv_FromUCI before use. Engine docs/measurements: docs/ENGINE.md (tests/match).
