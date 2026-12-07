# Online play

Chess Teacher plays live games on a **Beginner Chess server** (protocol v1, JSON over WebSocket).
The default is the public server `wss://freedomnet.tech/chess/ws`, shared with the Beginner Chess
program: one lobby, the same accounts and ratings. Chess Teacher identifies itself in `hello` with
`client_name = "ChessTeacher"`; the server needed no change. The server code is not part of this
repository and must not be changed from here (it belongs to `../ChessMaster`).

## Modules
| File | Role |
|------|------|
| `src/net.bas` | WebSocket client on a worker thread: libcurl ≥ 8.11 loaded at run time (Linux), WinHTTP (Windows 8+). Errors are translation keys (`net.err.*`). `wss://` always verifies certificates; plain `ws://` only to localhost. |
| `src/online.bas` | Protocol state machine without UI: hello/welcome, guest/account login, resume with a session token, lobby, quick match, challenges, moves with `expected_ply`, clocks, draws, resign/abort/claims, profile, history, leaderboard, reconnect with backoff, ping. Events queue for the UI (`Online_NextEvent`). |
| `src/scr_online.bas` | Screens: lobby, game, profile, leaderboard and dialogs. `Online_Pump()` runs every frame on every screen (an incoming challenge or game start shows anywhere). |
| `tests/test_online.bas` | Offline checks from canned messages; live checks against a server (below). |

Rules: the server is authoritative; a move is first checked with `rules.bas` (`Pos_FindLegal`) and
then sent; the board is rebuilt from the server's move list. Finished games are archived in
`games/<stamp>_online.pgn` and added to the history (`hist.online.*`).

## Privacy
Nothing connects until the user opens **Play online**. Sent: the nickname or user name, the password
when logging in or registering (over TLS), moves and game actions, client name and version. The
session token for "remember me" is stored with `keystore.bas` (libsecret / Windows Credential Manager,
id `online:<host>`), never in `settings.ini`. Settings keep only the server address, the last
nickname/user name and the time control.

## Testing
* Offline part: `./build.sh test` runs `tests/test_online` (no network).
* Full live test against a **local** server (two copies play: quick match to checkmate, challenge +
  abort, draw offer declined/countered/accepted; then a throw-away account is registered, resumed,
  and deleted):
  1. Copy the Beginner Chess server code to a scratch folder (read-only use of `../ChessMaster`), make
     a venv with its requirements and a config with `port = 18765`, a scratch database, and guests,
     registration and rated games enabled.
  2. `python -m beginnerchess_server --config local.toml`
  3. `CT_ONLINE_URL=ws://127.0.0.1:18765/chess/ws ./tests/test_online` (also `test_online.exe` under wine).
  The server allows 5 `delete_account` per IP and hour; each full run uses 2, so restart the local
  server after two runs.
* Safe check on the public server (no accounts, no quick match, so no stranger is paired with the test):
  `CT_ONLINE_GUESTONLY=1 CT_ONLINE_URL=wss://freedomnet.tech/chess/ws ./tests/test_online`.
  Run it rarely; never run the full live test against the public server.
* GUI: `--data <scratch dir>` with `online_server=ws://127.0.0.1:18765/chess/ws` in its
  `settings.ini`; `tests/test_online --peer` (with `CT_ONLINE_URL`) acts as an opponent that joins a
  3+0 quick match and plays fool's mate.

## Verified (2026-12-07)
* Local server: Linux 85 + 22 checks, wine (WinHTTP) 85 + 22; GUI against the local server: guest login,
  quick match, moves by clicking, mate, PGN archive and history entry.
* Public server: guest-only check, 77 + 26 checks (TLS with the real certificate, Linux/libcurl).
* Not yet: WinHTTP against the public server on a real Windows PC.
