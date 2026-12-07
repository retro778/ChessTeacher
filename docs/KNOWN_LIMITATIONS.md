# Known limitations (version 0.10.0)

## Left out on purpose
Swiss tournaments (see docs/TOURNAMENTS.md), Chess960, telemetry. The menu
only shows features that work.

## Rules
* Dead positions are detected by material only (see RULES.md); blocked pawn fortresses are not.
* Draw claims are made in the current position; claiming "with the intended move" is not a separate action.
* Standard chess only (no Chess960).

## Text and layout
* Bidi: explicit embeddings/overrides (LRE, RLE, LRO, RLO, PDF) are ignored (the program never
  produces them); isolates are fully supported. Hebrew niqqud/cantillation are not used (no mark
  positioning); TrueType hinting and kerning are not applied.
* Caret placement in a text field that mixes Hebrew and Latin is approximate (exact for pure
  Hebrew or pure Latin text).
* Saved-game file names are reduced to ASCII; the full (Hebrew) title is kept inside the PGN.
* Layout was checked automatically (cut or unreachable text and buttons) on all screens in both
  languages at 800x560, 1024x600, 1280x720, 1366x768 and 1920x1080 and at interface/text sizes up
  to 160 %/150 %. At the largest sizes in small windows, long button labels are shortened with "..."
  (the full text is in the tooltip) and some panels scroll; nothing is out of reach.
* Contrast and keyboard use were checked by eye on screenshots, not with a screen reader; there is no
  screen-reader support.

## Platforms
* Windows 32-bit builds are cross-compiled with the Windows FreeBASIC compiler running under wine
  and have been run under wine only. They have **not** been tested on real Windows.
* `build.sh win32` needs the local `tools/` folder (FreeBASIC win32 package + SDL2 mingw package).
* Still to check on a real Windows PC: start-up from the zip, window icon and title, Hebrew text input
  (IME), high-DPI scaling, sound with bass.dll, Stockfish speed, WinHTTP with real HTTPS services and
  proxies, Credential Manager, file paths with Hebrew letters, %APPDATA% location, full screen.
* The Linux package uses the system SDL2 (`libsdl2-2.0-0`); it was tested on MX Linux (Debian 12 base)
  only. The bundled Stockfish is the official x86-64 (AVX2) build; older CPUs need another binary.

## Online play
* Tested against a local copy of the server (Linux and wine), in the real window against the local
  server, and with a short guest-only check against the public server (Linux). Not yet tested: WinHTTP
  against the public server on real Windows, behind proxies, and a game against the Beginner Chess
  program itself.
* Linux needs libcurl 8.11 or newer (WebSocket support); older systems show a clear message.
* No chat, spectating, correspondence games or password recovery (the server has none).
* The online rating is the server's; it is separate from the training rating.

## Engine and computer play
* The 32-bit Windows Stockfish is a build made here (no official one exists); it was verified
  under wine (identical bench) but not yet on real Windows. It is about half as fast as 64-bit.
* Level strength labels are descriptions, measured only with small test matches.
* The computer never resigns. Pondering (thinking on the opponent's time) is not used.
* The game report uses a short search per position (0.25 s by default); move classifications are
  heuristics (docs/ANALYSIS.md) and may differ from a longer analysis.
* The daily plan's puzzles are the course's graded move exercises (no separate puzzle database yet).
* Opening drills accept only the main line stored in `data/openings/plans.txt`.
* Backups are restored from the `backups` folder of the data directory (copy a file there to restore
  it on another computer); there is no file chooser.

## Optional AI tutor
* Tested only against a local fake server that imitates the documented formats - not against the real
  Anthropic, OpenAI or Ollama services, and not with the Windows Credential Manager on a real PC.
* Answers are written by the AI service and can be wrong; they are not checked move by move.
* Without a Secret Service (Linux) the key has to be entered again in every session.
* Requests are not streamed: the whole answer appears at once.

## Tournaments and rating
* Games between two computer opponents are simulated from nominal strengths, not played.
* Level strengths and the training rating use a program-internal scale (docs/TOURNAMENTS.md); they are
  not Elo/FIDE ratings and depend on the engine in use.
* A tournament game that is left unfinished can be continued from the autosave; starting another game
  replaces the autosave, and the tournament game is then started again from the beginning.
* Opponent styles have no effect at levels that use the engine's own strength limit or full strength.

## Course content
* Interference and defensive tactics are explained with questions, but have no engine-checked board
  exercise yet; minor-piece endings beyond the wrong-coloured bishop and conversion are brief.
* Strategy moves are checked to be sound (not necessarily unique); square and choice questions are
  hand-written.
* Play-out exercises use the engine at full strength with 0.5 s per move; the built-in engine is
  weaker than Stockfish, so goals are easier when Stockfish is not available.
* Famous games: 8 games. Their scores were checked against one named public source each (Wikipedia
  or Edward Winter); not against a full historical database.

## Tutor and course
* The tutor's mistake check uses a short engine search (0.4 s) and a 1.5-pawn threshold; its
  pattern rules (hanging pieces, forks, threats) ignore pins and x-rays. Explanations are a guide.
* Tutor mistakes of a game are not kept when the program is closed in the middle of the game.
* Course module tests do not yet adapt to the result beyond the lesson score and review date.

## Clocks
* Taking back a move in a game with clocks does not restore the clock times.
