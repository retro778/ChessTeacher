# Progress checklist

Legend: [x] done and verified · [ ] not done yet · (partial) noted where relevant.
Last updated: 2026-12-07 (version 0.10.0: online play).

## Milestone 1 — inspection, dependencies, architecture, build  ✅
- [x] Workspace inspected (empty except `prompt.txt`, `bass.dll`); Beginner Chess (`../ChessMaster`) found but **not modified** and not used as a code base
- [x] Toolchains verified: fbc 1.20 Linux; fbc32 1.10.1 under wine for Windows cross-builds
- [x] SDL2, BASS, fonts, Stockfish availability and licences checked (`docs/DEPENDENCIES.md`)
- [x] Plan and architecture (`docs/PLAN.md`), build script `build.sh` (`test`, `win32`)

## Milestone 2 — board, rules, save/load, scalable bilingual UI  ✅
- [x] Rules: legal moves, check/mate/stalemate, castling restrictions, en passant, all promotions (perft verified)
- [x] Draws: threefold & fifty-move claims, fivefold & 75-move automatic, dead positions (documented subset), checkmate precedence
- [x] Resignation, agreed draws (two-player mode), clocks with increment and FIDE 6.9 timeout adjudication
- [x] FEN import/export with validation messages; PGN import/export with variations, comments, NAGs; round trips tested
- [x] Move navigation, variations (add / promote / delete) on the analysis board
- [x] Position setup screen with live validation and castling-rights handling
- [x] Save/resume: automatic save after every move, named saves, open/delete, clipboard PGN/FEN
- [x] Safe storage: atomic write + checksum + `.bak` recovery (tested with damaged files)
- [x] Own TrueType rasterizer, font fallback (Latin, Hebrew, chess symbols), glyph cache
- [x] Unicode bidi (UAX #9) — 91 626 Unicode conformance tests pass; notation isolates in Hebrew text
- [x] Hebrew and English UI with a visible language button; switching keeps the current game/screen
- [x] Translations in `data/lang/en.txt`, `he.txt` (key parity tested, placeholders checked)
- [x] Resizable window, full screen (F11), window size presets, UI scale and text size settings
- [x] Three atmospheres (Classical, Romantic, Modern) × light/dark, 6 board palettes, 4 piece sets
- [x] Coordinates, last-move highlight, legal-move dots/rings, arrows, move animation (all optional)
- [x] Click-to-move, drag-and-drop, keyboard board cursor, promotion picker (mouse + Q/N/R/B)
- [x] Side-to-move shown in words + marker (not by colour alone); check announced in text
- [x] Tooltips, toasts, dialogs, keyboard focus navigation (Tab / Shift+Tab / Enter)
- [x] Optional audio via BASS (synthesised effects + original music loop; user music folder); silent without BASS/device
- [x] Built-in bilingual help (rules, controls, shortcuts, privacy, licences)
- [x] Tests: `test_rules`, `test_game`, `test_bidi`, `test_storage`, `test_text` (all pass on Linux and as win32 builds under wine)
- [x] Rendered screens inspected (Hebrew and English at 1366×768, 1920×1080 and 1024×700; real window at 1280×760 and 1024×700)
- [x] Real-window checks with xdotool: click-to-move, drag-and-drop, language switch mid-game, resize, takeback key, quit+autosave
- [x] Windows 32-bit cross-build under wine: program window opens, BASS loads, tests pass. **Not tested on real Windows.**

## Milestone 3 — engine and computer play  ✅
- [x] Process layer: Linux fork/execv + pipes; Windows CreateProcessW + pipes; reader thread with mutex queue
- [x] UCI client: handshake, options, position/go/stop, info + MultiPV parsing, timeouts (`src/uci.bas`)
- [x] Failure handling: missing file, silent engine, crash, ignored stop (kill), illegal bestmove — tested with `tests/fake_engine`
- [x] Every engine move validated by rules.bas; PV converted to SAN only while legal
- [x] Built-in UCI engine `ctengine` (both platforms) — measured against Stockfish 19 (docs/ENGINE.md)
- [x] Stockfish 19 Linux detected automatically; automatic fallback to the built-in engine on failure
- [x] Stockfish 19 cross-compiled for Windows 32-bit with zig 0.17 (SSE4.1 + SSE2 builds), bench identical to the official binary, auto-detected, fallback chain tested
- [x] 10 levels: human-like choice method (1–5), engine strength limit (6–9, if supported), full strength (10); levels verified to be ordered by small matches
- [x] Play the computer: colour choice, level, clocks, takeback to the player's move, "Move now", draw offers/claims
- [x] Engine analysis on the analysis board (MultiPV, White's point of view, depth, stop/restart on navigation)
- [x] Engine settings screen: mode, path, file browser, detection, test with result, threads/hash/time/lines
- [x] Responsive UI while thinking (all engine work polled per frame); no engine processes left after quitting
- [x] Tests: `test_uci` (36), `test_opponent` (85) pass on Linux and as win32 builds under wine
- [x] Screens inspected in both languages (game vs computer, analysis, new-game dialog, engine screen); real-window game vs computer (Black, level 1, takeback)

## Milestone 4 — learning path and teaching mode  ✅
- [x] Course data format (docs/COURSE_FORMAT.md), loader and validator (`src/course.bas`); content separate from code
- [x] Module A Foundations: 14 lessons + test (board, all pieces, check, mate/stalemate, castling, promotion, en passant, notation, first mates)
- [x] Module B Beginner play: 8 lessons + test (piece values, undefended pieces, safe moves, development, centre, king safety, thinking checklist, early queen attacks)
- [x] All content bilingual (English + Hebrew), notation as LTR isolates; 135 steps, 106 graded; 14 tactical answers verified by Stockfish 19 and by the built-in engine
- [x] Step types: text, click squares, play a move / a line with replies, multiple choice; move patterns (capture, check, mate, safe, ...)
- [x] Feedback: specific explanations for typical wrong moves, hints in 3 levels (tip, marked piece, solution), retry, skip
- [x] Grading (1 / ½ / 0), pass mark 70 %, completion state, best score, review date (spaced), missed exercises recorded
- [x] Placement test (17 items with `covers`) marks known lessons; skipping and free choice of lessons; prerequisites shown as recommendations
- [x] Course map (modules, progress numbers and bars, status icons with text, recommended next lesson) and lesson player screens
- [x] Progress file `progress.dat` (atomic, checksum, backup recovery) — `tests/test_progress`
- [x] Offline tutor (`src/tutor.bas`): hanging pieces, mate threats, move motifs, forks, 4 hint levels, mistake explanations with categories → lesson links; opening plans (12 openings, `data/openings/plans.txt`)
- [x] Teaching mode in computer games: Guided / Hints on request / Independent / Tournament, always shown on screen; background analysis while the player thinks; blunder check after each move; guided warnings with takeback; "find the piece in danger" question; opening plans and comments on the computer's moves; game summary with recommended lesson; no takebacks under tournament conditions
- [x] Tests: `test_course` (88), `test_tutor` (41), `test_progress` (16) — Linux and win32 (wine)
- [x] Screens inspected in both languages (course map, lesson steps, wrong-move feedback, summary, guided panel, tutor warning); real-window lesson run (wrong/right square, progress saved)
- [ ] "play" exercises (play out a position against the engine) — format reserved, needed for endgames (milestone 6)

## Milestone 5 — analysis, daily practice, progress  ✅
- [x] Full-game analysis (`src/analysis.bas`, GUI-free, asynchronous, cancellable; partial results kept): win-chance based classification (?!, ?, ??), documented as heuristics (docs/ANALYSIS.md)
- [x] Game report screen: per-side counts and average loss, evaluation graph (click to select), key moments with tutor explanations, phase summary, opening name, lesson recommendations, all moves, board with played/better move arrows, annotated PGN save/copy, "practise here"
- [x] Entry points: game-over dialog and play/analysis toolbar ("Analyse game"); finished games against the computer archived in `<data>/games` and annotated after analysis
- [x] Hint levels 1–4 with verified engine continuation (done in milestone 4, teaching mode)
- [x] History (`history.dat`): lessons, reviews, drills, games, analyses, rest days, mistake categories; weaknesses by frequency; game statistics; adaptive level suggestion
- [x] Daily plan (10/20/30/60 min): due missed exercises, due lesson reviews, puzzles weighted to weak categories, next lesson, opening drill (White/Black alternate), last-game analysis, training game; rest day / later without penalties; welcome-back note; plan saved per day
- [x] Drill mode in the lesson player (exercises from several lessons; opening drill as a generated line step); results update progress, review dates and the plan
- [x] Progress screen: summary, skills by topic (bars + numbers), what to work on (with lesson links), milestones, recent activity
- [x] Backup / export report / restore (checksummed bundle, safety backup before restore, damaged backups refused)
- [x] Tests: `test_analysis` (22, built-in engine and Stockfish), `test_planner` (39), `test_backup` (17) — Linux and win32 (wine)
- [x] Screens inspected in both languages; real-window run: game vs computer → resign → archive + history → report (Stockfish) → practise position; daily plan → opening drill (wrong + right moves) → plan item done

## Milestone 6 — expanded curriculum and famous games  ✅
- [x] Stronger engine verification in `test_course`: MultiPV 2, answers must be best and unique; line moves and automatic replies checked; `verify = sound` for strategy moves; play-out goals checked. Found and fixed flawed B1/B2 exercises and several of my own draft positions.
- [x] Line alternatives `a/b` for the last move of a line; tools `tests/probe`, `tests/fen`
- [x] "play" step type (play out against the engine; goals mate / promote / draw; hints with engine suggestion; restart; test mode); `Course_PlayStatus` unit tests; self-play check in screenshot mode
- [x] C Tactics (C1-C11 + test): forks, pins, skewers, discovered/double check, removing the defender, deflection/overload, back-rank and smothered mates, checks-captures-threats, decoys, interference (explained), in-between moves, defence
- [x] D Strategy (D1-D7 + test): pawn structure, weak squares/outposts, open files, good/bad bishop and bishop pair, space/initiative/exchanges, prophylaxis/planning, evaluation
- [x] E Openings (E1-E6 + test): principles, open games (Italian, Ruy Lopez), semi-open (Sicilian, French, Caro-Kann), closed (Queen's Gambit), flank/hypermodern (English, King's Indian); repertoire lines for both colours; typical mistakes (Légal, Elephant trap)
- [x] F Endgames (F1-F7 + test): queen/rook/ladder mates, opposition, king and pawn, square, Lucena, Philidor, key squares, pawn races, wrong bishop
- [x] G Schools (G1-G4 + test): Romantic, Classical, Hypermodern, modern dynamic / engine-informed, as overlapping approaches; exercises from the famous games
- [x] H Practical (H1-H5 + test): candidate moves and calculation, time management, defence, learning from games, preparation and conversion
- [x] Placement test extended with items for C, D, E, F; course map module list scrolls
- [x] Famous games: 8 games (1851-1999, all four styles), scores checked against named sources (doubts recorded), original commentary, replay/autoplay/navigation, guess the move with scoring, critical questions, explore on the analysis board and return; history entry
- [x] Daily plan: endgame play-out practice item
- [x] Tests: test_course 279 (77 engine checks), test_famous 13, test_planner 42; real-window run: course map scroll → famous games → guess mode (question, wrong and right guess) → explore → back
- [ ] Interference and defensive tactics have explanations and questions but no engine-checked position yet; minor-piece endings beyond the wrong bishop, and conversion exercises, are short

## Milestone 7 — tournaments and ratings  ✅
- [x] `src/tournament.bas` (GUI-free): round-robin and double round-robin (circle method / Berger), knockout with seeded bracket, byes, two-game matches and tiebreak games; standings with direct encounter, Sonneborn-Berger, wins; persistence (checksummed `<data>/tournaments/*.dat`, included in backups)
- [x] Swiss deliberately not offered (pairing rules not implemented/verified) - documented
- [x] Simulated computer-vs-computer results from nominal level strengths (marked ≈, reproducible)
- [x] Opponent profiles (`data/opponents.txt`): 10 invented characters, levels 1-10, styles (attack / solid / space / balanced) applied inside the level's loss limit, favourite first moves
- [x] Tournament screens: list with status and place, creation (format, size, strength, clock, opponent preview), table with tie-break explanation, pairings and results by round, the learner's game under tournament conditions, continue / back to the tournament
- [x] Local training rating (`src/rating.bas`): only unassisted games, performance start after 5 games, Elo-style updates, provisional below 20 games, clearly labelled; shown on the tournament and progress screens
- [x] History and milestones for tournaments; help text
- [x] Tests: test_tournament 110, test_rating 9, test_backup 19; headless integration (start a tournament game, resign, result recorded, next round simulated)
- [ ] Real-window test of tournament creation: stopped - the app window was covered by the user's browser (see CLAUDE.md "Real window"); the same flow was checked headlessly

## Milestone 8 — optional AI tutor  ✅
- [x] Official documentation read first (Anthropic Messages API via the claude-api reference, OpenAI Responses API, Ollama chat and OpenAI-compatible API) - docs/AI.md lists the formats and sources
- [x] Providers: Anthropic (refusal handling, server-side fallbacks and low effort where supported), OpenAI Responses, local Ollama, any OpenAI-compatible server; model and address editable
- [x] HTTP without build dependencies: libcurl loaded at run time (Linux), WinHTTP (Windows); worker thread, time limit, Stop; JSON reader `src/json.bas`
- [x] Keys: Secret Service via libsecret / Windows Credential Manager, otherwise session-only; never in files or logs; error texts redacted
- [x] Opt-in: off by default, per-service consent with the exact list of what is sent, cost note (no free access promised)
- [x] The AI only explains: engine evaluation and best line are passed as facts; answers marked as AI-written; never offered during a game
- [x] Screens: AI settings (from Settings), "Ask the AI" in the game report and on the analysis board / after a game; bilingual, answers in the interface language with notation as LTR isolates
- [x] Tests: test_json 19, test_ai 28 against a local fake server (Linux and wine)
- [ ] Not tested against the real services (no keys/models used), nor the Credential Manager on real Windows

## Milestone 9 — usability, packaging, verification, documentation  ✅
- [x] Layout audit built into the screenshot mode (`--uiscale`, `--textscale`, `DIR/audit.txt` lists cut text and widgets outside the window)
- [x] All 70 screens x 2 languages audited at 800x560, 1024x600, 1280x720, 1366x768, 1920x1080 and UI/text 140/130 % and 160/150 %: no unreachable widget anywhere; no cut text at the default size (6 long engine lines shortened at 800x560, by design); at 160/150 % some long button labels end in "..." (tooltip has the full text)
- [x] Fixes from the audit: scrolling main menu, scrolling report (summary + graph + details), "Ask the AI" inside the report panel, wrapping famous-game cards, scrolling setup panel, replay buttons sized to the board, text shrinks up to 20 % before "...", shorter Hebrew review label; crash (division by zero in the scroll bar) at very large sizes fixed
- [x] Keyboard: Tab/Shift+Tab focus, Enter/Space, board cursor with arrows, promotion keys, move navigation, F, Ctrl+Z, F1/F11/Esc - documented in the user guide; contrast checked by eye on screenshots (light and dark) - no screen reader support
- [x] Program icon (`tools/make_icon.py` from Noto Sans Symbols 2): window icon, embedded in chessteacher.exe, Linux menu icon
- [x] First-run check: clear message box when data or fonts are missing next to the program (tested with a broken copy)
- [x] Packages (`./package.sh` → `dist/`, private): Linux tar.gz (start script, menu entry, uninstall script, bundled Stockfish/ctengine/BASS), Windows zip (exe, SDL2.dll, bass.dll, ctengine, two 32-bit Stockfish builds, README-Windows.txt); licences in `docs/licenses`, summary `docs/THIRD_PARTY.md`
- [x] Packages tested from a clean unpack: Linux run (70 screenshots, 0 audit findings), desktop entry valid (desktop-file-validate) and removed again; Windows zip run under wine (70 screenshots, Stockfish 19 analysis); all 18 test programs pass on Linux and under wine
- [x] Documentation: `docs/USER_GUIDE.md`, `docs/USER_GUIDE.he.md`, `docs/RELEASE_NOTES.md`, README and KNOWN_LIMITATIONS updated (including the list of what still needs a real Windows PC)
- [ ] Not done: a test on a real Windows PC; tests against real AI services; a real-window click-through of all screens (headless screenshots were used because the window may be covered by the user's browser)

## After 0.9.0
- [x] 0.9.1: typed text reached no text field (SDL text input never enabled) - fixed in the main loop, confirmed by the user

## 0.10.0 - online play (2026-12-07)
User's decisions: shared lobby on the Beginner Chess server (`wss://freedomnet.tech/chess/ws`, no
server changes), full parity with Beginner Chess, tests against a local server copy + one short live
guest check. Details: `docs/ONLINE.md`.
- [x] `src/net.bas` (WebSocket: libcurl / WinHTTP), `src/online.bas` (protocol), `src/scr_online.bas`
      (lobby, game, profile, leaderboard, dialogs), JSON writer/accessors in `src/json.bas`, settings, keystore label
- [x] Guest and account login, remember me (token in the credential store), register, delete account,
      quick match, challenges, clocks, draw offer/accept/decline, resign, abort, claims after a disconnect,
      reconnect, ratings, leaderboard, profile and match history with replay
- [x] Finished games archived in `games/` and in the history; report and analysis board after the game
- [x] ~260 new keys in `en.txt`/`he.txt`; Help privacy text and user guides updated
- [x] Screenshot mode covers 9 online views in both languages; audit empty at 1366x768
- [x] `tests/test_online`: 51 offline checks; live against a local server 85 + 22 (Linux and wine);
      GUI click-through against the local server; public server guest-only check 77 + 26
- [x] Lobby layout fixed for small windows and large interface sizes (column widths from the text,
      two-line rows when narrow); audit has no online findings at 800x560 … 1920x1080
- [x] `server/`: copy of the Beginner Chess server (179 pytest tests pass from this tree); version 0.10.0,
      packages and a server archive by `./package.sh`
- [ ] Not done: WinHTTP against the public server on a real Windows PC; a game between Chess Teacher
      and the Beginner Chess program itself

## Next steps (exact)
All nine milestones of `prompt.txt` are done; online play was added in 0.10.0.
Possible follow-ups, only if the user wants them:
0. Online play: play one game against the Beginner Chess program; check on a real Windows PC. Keep
   `server/` in step with Beginner Chess (copy changes from there, never edit only here).
   At 800x560 the engine-analysis lines in "play_engineanalysis" are reported as cut (long Stockfish lines).
1. Run `dist/ChessTeacher-0.10.0-win32.zip` on a real Windows PC and go through the checklist in
   `docs/KNOWN_LIMITATIONS.md` ("Still to check on a real Windows PC"); fix what differs from wine.
2. Try the AI tutor with a real key or a local Ollama model (user's choice; it costs money online).
3. Content: more engine-checked exercises for interference/defence tactics, more minor-piece endings,
   more famous games (each with a named source).
4. Rebuild packages after changes: `./build.sh test && ./build.sh win32 && ./package.sh`.
