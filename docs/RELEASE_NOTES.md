# Release notes

## 0.10.0 - online play
* **Play online** (main menu): live games against people on the Beginner Chess server
  (`wss://freedomnet.tech/chess/ws`), sharing its lobby, accounts and ratings with the Beginner Chess
  program. Guest or account (user name + password only; "remember me" keeps a token in the system's
  credential store), quick match, challenges, clocks, draw offers, resign, cancel, reconnection, claims
  when the opponent has left, online rating, leaderboard, profile with match history and replay,
  account deletion. Finished games go to `games/` and the history, with the game report available.
  Nothing connects before "Play online" is opened. Details: `docs/ONLINE.md`.
* New modules `net.bas` (WebSocket over libcurl ≥ 8.11 on Linux, WinHTTP on Windows 8+), `online.bas`
  (protocol), `scr_online.bas` (screens); `tests/test_online` (offline checks, plus live checks against
  a local server or a guest-only check against the public one).
* The server is included in `server/` (an unchanged copy of the Beginner Chess server, Python, MIT)
  with its tests and deployment files, and as a separate archive in the release.
* Help: the privacy text now says when the program uses the internet.

## 0.9.1 - bug fix
* Text fields accepted no typed letters (Hebrew or English): SDL text input was switched off at start-up
  and never switched on. It is now on while a text field has the focus (save-game name, FEN in the
  position setup, AI tutor settings and questions). Confirmed by the user in the real window.
* `build.bat` (native Windows build) brought up to date with all modules and the icon; tested with
  wine's `cmd`.

## 0.9.0 (milestone 9) - private build
* Layout audit in the screenshot mode (`--screenshots DIR [WxH] [--uiscale N] [--textscale N]`
  writes `audit.txt` with cut or unreachable text and buttons). Fixed with it: the main menu scrolls
  at large sizes, the game report's summary, graph and details scroll together and the "Ask the AI"
  button sits inside the panel, famous-game cards wrap long player names, the position setup panel
  scrolls, the replay buttons fit under the board, labels shrink a little before being shortened.
* Fixed a crash (division by zero) on the progress screen at very large interface sizes.
* Program icon (window, Windows executable, Linux menu entry).
* Start-up check: a clear message when data or font files are missing next to the program.
* Packages: Linux tar.gz with start script, menu entry and uninstall script; Windows zip.
* Documentation: user guide in English and Hebrew, third-party licences, release notes.

## 0.8.0 (milestone 8)
Optional AI tutor: Anthropic, OpenAI, Ollama or an OpenAI-compatible server, opt-in, keys in the
system credential store or for the session only.

## Earlier milestones
* Milestone 7: tournaments (round-robin, double round-robin, knockout) against ten computer
  characters; training rating.
* Milestone 6: course modules C-H (tactics, strategy, openings, endgames, schools of thought,
  practical play), play-out exercises, eight famous games.
* Milestones 1-5: rules, board and bilingual interface; play against the built-in engine and
  Stockfish; analysis board and setup; teaching mode with the offline tutor; the first course
  modules, placement test, daily plan, progress, game reports, backups.
