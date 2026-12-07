# Chess Teacher - user guide

Chess Teacher is a personal chess school for Linux and Windows, in English and Hebrew. Everything
except "Play online" (and the optional AI tutor) works completely offline. (Hebrew guide: `USER_GUIDE.he.md`.)

## Starting
* **Linux:** unpack the archive anywhere and run `./chess-teacher.sh` (or `./chessteacher`).
  `./install-desktop-entry.sh` adds a menu entry for the current user. Needs SDL2 (`libsdl2-2.0-0`).
* **Windows:** unpack the zip and run `chessteacher.exe`. Nothing is installed.
* **Your data** (progress, settings, saved games, tournaments, backups) is kept in
  `~/.local/share/chess-teacher` (Linux) or `%APPDATA%\ChessTeacher` (Windows). An empty file
  `portable.txt` next to the program keeps the data in a `userdata` folder beside it instead.

## The main menu
| Button | What it does |
|--------|--------------|
| Today's training | a plan for 10/20/30/60 minutes: reviews, missed exercises, tactics, the next lesson, an opening drill, endgame practice, a training game |
| Learn chess | the course map: eight modules from the board to practical play, a placement test, famous games |
| Play the computer | a game with 10 levels and four kinds of help (guided, hints, independent, tournament conditions) |
| Two players / Analysis board / Set up a position | games on one computer, free analysis with the engine, any position |
| Tournaments | round-robin or knockout tournaments against computer characters |
| My progress | skills by topic, results, training rating, milestones, history, backup and restore |

Language button (top): English / עברית at any time - the current game or lesson stays open.

## The course
Each lesson has a goal, short explanations on the board, guided practice and graded exercises
(click squares, play a move or a line, multiple choice, or play a position out against the computer).
**Hint** gives a tip, then marks the piece, then shows the solution (no points). 70 % passes a lesson;
the course tells you when to review it and repeats exercises you missed. The placement test marks
lessons you already know. Every lesson stays open - prerequisites are recommendations.

## Games against the computer
Assistance: *Guided learning* (opening plans, comments, a warning before a likely blunder with a
takeback), *Hints on request*, *Independent practice*, *Tournament conditions* (no help, no takebacks).
After the game: **Analyse game** - an evaluation graph, key moments with better moves and lessons to
practise; the annotated game can be saved as PGN. Move classifications are guides from a short engine
search, not exact verdicts.

## Famous games
Replay eight famous games (1851-1999) with commentary, autoplay, **Guess the move** and questions on
critical positions; **Explore from here** opens the position on the analysis board.

## Tournaments and the training rating
Round-robin (once or twice) or knockout with tiebreak games. Your games are real; games between two
computer characters are simulated and marked ≈. The **training rating** counts only your games without
help, appears after 5 games and is provisional below 20; it is not a FIDE or online rating.

## Play online
**Play online** connects to the Beginner Chess game server (`wss://freedomnet.tech/chess/ws`): the same
lobby, accounts and ratings as the Beginner Chess program, so players of both programs meet.
* **Guest:** choose a nickname (others see `Guest_<name>`). Guest games are casual and not kept on the server.
* **Account:** only a user name and a password (no e-mail, so a lost password cannot be recovered).
  Accounts keep a match history and an online rating (separate from the training rating); rated games
  are possible between two accounts. "Remember me" keeps a login token, never the password, in the
  system's credential store. The profile screen can delete the account.
* **Quick match** pairs you with the next player who wants the same time and bonus; **Challenge**
  invites a player from the list. Games have clocks; you can offer a draw, resign, or cancel before
  both sides moved. If the connection drops, the program reconnects and the game continues; if the
  opponent does not come back, you can claim the win or a draw.
* Finished games are saved in `games/` and listed in your history; "Analyse game" opens the report.
* Only your nickname or user name and your moves are sent. **Server address...** can point to another
  Beginner Chess server. Linux needs libcurl 8.11 or newer; Windows needs Windows 8 or newer.

## Progress and backups
**My progress > Create backup** writes one file with everything to the `backups` folder; **Restore**
first backs up the current data and refuses damaged files. **Export report** writes a text summary.

## Settings
Language, light/dark theme, board and piece styles, interface and text size (70-160 %), coordinates,
move hints, sounds and music, window/full screen (F11), engine (built-in or Stockfish, threads, memory,
thinking time), and the optional **AI tutor** (see below).

## Optional AI tutor
Off by default. In *Settings > AI tutor settings* choose a service (Anthropic, OpenAI, Ollama on your
computer, or an OpenAI-compatible server), the model, an API key if needed (stored in the system's
credential store, or for the session only), and confirm what is sent. Then **Ask the AI** in the game
report or on the analysis board. Only the position, the engine's evaluation and line, and your question
are sent. Online services may charge for requests. The AI can be wrong; the engine and the rules decide.

## Keyboard
| Key | Action |
|-----|--------|
| Tab / Shift+Tab, Enter or Space | move between controls / press the focused control |
| Arrow keys (board focused), Enter | move the cursor on the board, pick up and put down a piece |
| Q R B N | choose the promotion piece |
| Left / Right, Home / End | previous / next move, start / end (games, replays, reports) |
| F | flip the board |
| Ctrl+Z | take back (when allowed) |
| Enter | next step in a lesson |
| F1 / F11 / Esc | help / full screen / back |

## Troubleshooting
* **No sound:** BASS is missing or the sound is off in the settings - the program works without it.
* **Stockfish not found:** the built-in engine is used; choose a UCI engine in *Settings > Engine*.
* **The text is too large or small:** *Settings > Interface size / Text size*.
* **Damaged save:** saves keep a backup copy and are restored from it automatically; full backups can
  be restored in *My progress*.
* Problems are written to `chessteacher.log` in the data folder (it never contains API keys).
