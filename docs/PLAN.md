# Chess Teacher / מורה לשחמט — implementation plan

Private project for personal use (not published or distributed). Full specification: `prompt.txt`.

## Technical choices (verified 2026-10-26)

| Area | Choice | Why |
|------|--------|-----|
| Language | FreeBASIC 1.20 (Linux x86_64, `~/fbdev/bin/fbc`); Windows: FreeBASIC 1.10.1 win32 (`fbc32.exe`, winlibs gcc 9.3) | required by the spec |
| Window, input, clipboard | **SDL2** (zlib licence) | the FreeBASIC gfxlib cannot do user-resizable windows; SDL2 gives resizing, desktop full screen, text input (UTF-8), clipboard, on both targets. Linux: system `libSDL2-2.0.so.0`; Windows: `SDL2.dll` 2.30.9 (i686) |
| Drawing | own software canvas (32-bit pixels) with anti-aliased shapes (`src/gfx.bas`) | identical output on both platforms, easy headless screenshots for testing |
| Fonts | own TrueType reader + coverage rasterizer (`src/ttf.bas`), Noto Sans / Noto Sans Hebrew / Noto Sans Mono / Noto Sans Symbols 2 (OFL 1.1), DejaVu Sans, FreeSerif | no FreeType DLL needed on Windows; Hebrew needs no complex shaping (no niqqud used) |
| Bidirectional text | own implementation of UAX #9 (`src/bidi.bas`): weak types, paired brackets, neutrals, isolates, line reordering, mirroring | passes all 91 626 applicable Unicode 16.0 conformance tests (`tests/test_bidi`). Hebrew strings are never reversed by hand |
| Notation in Hebrew | text between backticks is a left-to-right isolate (LRI…PDI) | SAN/PGN stays readable inside right-to-left text |
| Audio | BASS 2.4.18.3, loaded at run time (`DyLibLoad`); all sounds and the music loop are synthesised by the program | missing BASS or audio device = silent program, never a failure. BASS is free only for non-commercial use (not open source) |
| Chess rules | own move generator (`src/rules.bas`) — the only authority on legality | verified by perft on 9 reference positions |
| Engine | any UCI engine as a separate process (`src/proc.bas`, `src/uci.bas`); built-in FreeBASIC engine `ctengine.bas` for both targets; Stockfish 19 on Linux | see docs/ENGINE.md |
| Persistence | data directory (`~/.local/share/chess-teacher`, `%APPDATA%\ChessTeacher`, or `userdata/` next to the program when `portable.txt` exists); atomic writes with checksum and `.bak` fallback | an interrupted write never destroys the last valid file |

## Architecture (modules)

```
chessteacher.bas          application lifecycle, frame loop, screenshot mode
src/app.bi, app_common    shared app state, top bar, autosave, helpers
src/scr_*.bas             screens: menu, play/analysis, setup, settings, help (later: learn, train, tournaments...)
src/ui.bas                widgets, scaling, focus/keyboard, scrolling, dialogs, tooltips, RTL mirroring
src/boardview.bas         board widget: drawing, click/drag/keyboard moves, promotion, arrows, piece sets
src/text.bas, ttf.bas     font fallback chains, glyph cache, wrapped bidi paragraphs
src/bidi.bas              Unicode Bidirectional Algorithm
src/gfx.bas               canvas, AA shapes, rasterizer, BMP output
src/platform.bas          SDL2 window/input/clipboard (nothing else touches SDL)
src/rules.bas             board, legal moves, FEN, SAN/UCI, mate/stalemate/dead positions
src/game.bas              game tree (variations, comments), draw rules, results, clocks
src/pgn.bas               PGN import/export
src/i18n.bas              translations from data/lang/*.txt
src/storage.bas           paths, atomic checked saves, logging
src/settings.bas          preferences
src/theme.bas             interface atmospheres and board palettes
src/audio.bas             BASS wrapper + generated sounds/music
src/proc.bas, uci.bas     engine processes and the UCI protocol; opponent.bas: computer levels
src/app_engine.bas        engine choice, start on demand, fallback; scr_engine.bas: engine settings screen
ctengine.bas              the built-in UCI engine (separate program)
src/course.bas, progress.bas, tutor.bas   course data, progress, offline tutor (GUI-free)
src/scr_learn.bas, play_tutor.bas        course map + lesson player; teaching mode in games
src/analysis.bas, history.bas, planner.bas, backup.bas   game analysis, history, daily plan, backup
src/scr_report.bas, scr_today.bas, scr_progress.bas      report, daily plan and progress screens
src/famous.bas, scr_games.bas            famous games (data/games) and their screens
src/tournament.bas, rating.bas, scr_tourney.bas   tournaments, training rating, screens
src/ai.bas, ai_tutor.bas, http.bas, json.bas, keystore.bas, scr_ai.bas   optional AI tutor
```

Course content, translations and famous games are data files under `data/`, separate from logic.

## Milestones

1. Workspace inspection, dependency verification, architecture, build setup — **done**
2. Playable board with correct rules, save/load, scalable UI, verified Hebrew/English rendering — **done**
3. UCI integration and computer play (engine setup screen, levels, cancellation, failure handling) — **done**
4. Initial learning path (Foundations + Beginner play), exercises, teaching mode, offline tutor — **done**
5. Analysis (current position, full game, report), daily practice planner, progress tracking — **done**
6. Expanded curriculum (tactics, strategy, openings, endgames, schools, practical) and famous games — **done**
7. Tournaments (round-robin, elimination, Swiss if verified), opponent profiles, local training rating — **done** (no Swiss)
8. Optional AI tutor providers (OpenAI, Anthropic, Ollama/compatible), secure key handling — **done**
9. Usability, packaging, cross-platform verification, bilingual user guide

Progress and remaining work: `docs/PROGRESS.md`. Limitations: `docs/KNOWN_LIMITATIONS.md`.
