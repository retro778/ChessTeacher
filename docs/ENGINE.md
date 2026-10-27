# Chess engines and computer levels

## Architecture
* `src/proc.bas` — child process with redirected stdin/stdout. Linux: `fork` + `execv`, two pipes,
  `SIGPIPE` ignored, close-on-exec on our ends, the child runs in the engine's folder. Windows:
  `CreateProcessW` (UTF-16 path), inherited pipe handles, `CREATE_NO_WINDOW`.
* `src/uci.bas` — UCI client, independent of the interface. A reader thread queues engine output
  under a mutex; `Eng_Poll` (once per frame) processes it, so the interface never waits for the
  engine. Handshake (`uci`/`uciok`, `isready`/`readyok`), options, `position fen … moves …`,
  `go movetime|depth|nodes|wtime…|infinite`, `stop`, `info` parsing (depth, score cp/mate, bounds,
  MultiPV, nodes, PV) and `bestmove`.
* Failure handling (all tested in `tests/test_uci` with `tests/fake_engine`): missing or
  non-executable file, no handshake within 10–15 s, crash/exit at any time, engine that ignores
  `stop` (killed 6 s after `stop`), garbage or illegal `bestmove`.
* **Engine moves are suggestions.** Every move is checked with `rules.bas` (`Mv_FromUCI`) before it
  is played or shown; PV lines are converted to SAN only up to the first illegal move.
* `src/app_engine.bas` — which engine is used: *automatic* (configured or detected external engine,
  else built-in), *built-in*, or *external*. When an external engine fails during use, the program
  switches to the built-in engine automatically and says so.

## Engines
| Engine | Platforms | Strength (measured, see below) | Licence |
|--------|-----------|--------------------------------|---------|
| Chess Teacher Engine (built-in, `ctengine.bas`) | Linux x86_64, Windows x86 (32-bit) — built from this project's source | roughly between Stockfish 19's `UCI_Elo` 1800 and 2200 settings at 0.3 s/move (small sample) | project code |
| Stockfish 19 (external, optional) | Linux x86-64 (official binary); Windows x86 32-bit (cross-compiled here, see below) | very strong | GPL-3.0, separate program |

Built-in engine: iterative deepening, PVS alpha-beta, transposition table, quiescence search,
null-move pruning, late-move reductions, killer/history ordering, MultiPV; tapered evaluation
(material, piece-square tables, pawn structure, passed pawns, rooks on open files, bishop pair, king
shelter). About 1 million nodes/s on the development PC (Linux x86_64). Move generation is the
program's own `rules.bas`.

### Measured results (tests/match, 300 ms per move, openings varied, colours alternated)
| Match | Score of the first engine |
|-------|---------------------------|
| built-in vs Stockfish 19 `UCI_Elo` 1320 | 8 / 8 |
| built-in vs Stockfish 19 `UCI_Elo` 1800 | 6 / 10 |
| built-in vs Stockfish 19 `UCI_Elo` 2200 | 3 / 10 |
| built-in level 1 vs level 3 | 0 / 8 |
| built-in level 3 vs level 5 | 0.5 / 8 |
| built-in level 5 vs level 7 | 0 / 8 |

These are small samples. Stockfish's `UCI_Elo` is the engine's own calibration (its developers anchor
it to engine rating lists at a specific time control); it is **not** a human or FIDE rating, and the
program never presents it as one.

## Levels (`src/opponent.bas`)
| Level | Method | Budget | Max loss of a chosen move | Notes |
|-------|--------|--------|---------------------------|-------|
| 1 | choose among 8 lines | 2 500 nodes | 450 cp | frequent mistakes, can leave pieces hanging |
| 2 | 8 lines | 5 000 | 300 cp | |
| 3 | 6 lines | 10 000 | 200 cp | takes forced mates from here on |
| 4 | 5 lines | 25 000 | 130 cp | |
| 5 | 4 lines | 60 000 | 80 cp | |
| 6–9 | engine `UCI_Elo` 1320 / 1600 / 1900 / 2300 at 0.6 s if supported; otherwise choice with 3–2 lines, 150k–1.2M nodes, 50–8 cp | | | |
| 10 | full strength | engine move time setting (default 2 s) or the game clock | | |

"Choice" means: the engine searches several candidate moves (MultiPV) with a small budget; the
program picks one of the moves that lose at most the level's limit compared with the best line,
with probability falling exponentially with the loss (temperature 220 → 6 cp). The moves are always
among the engine's candidates, so weaker levels make human-like inaccuracies, never random moves.
Weaker levels wait about 0.8 s before moving so their moves do not appear instantly.

Draws: the computer accepts a draw offer only if its last evaluation is at least 0.30 pawns worse
for itself; it claims threefold repetition / fifty-move draws when its evaluation is ≤ 0. It does
not resign.

## Windows 32-bit
No official 32-bit Windows Stockfish exists (checked all GitHub releases sf_7–sf_19). It is
therefore **cross-compiled here** with the installed zig 0.17.0 (`tools/build_stockfish_win32.sh`):

* official `sf_19` source archive and the official network `nn-1a298aa575a0.nnue` (SHA-256 checked
  by Stockfish's own `scripts/net.sh`);
* compiler `zig c++ -target x86-windows-gnu`, `COMP=clang target_windows=yes`, with
  `-Wno-date-time` (Stockfish uses `__DATE__`) and LTO turned off (with LTO the 32-bit link lost
  libm/pthread calls);
* one local fix in `incbin/incbin.h`: on 32-bit Windows the `.global` directive lacked the `_`
  symbol prefix that the labels get, so the embedded network was not exported;
* two builds: `x86-32-sse41-popcnt` (faster) and `x86-32-sse2` (any CPU since the Pentium 4).

Verification (under wine): `bench` gives **2 497 913 nodes for both builds — identical to the
official Linux x86-64 binary**, i.e. the same search; `test_uci` (mate in one, MultiPV, stop within
1 s) passes with the 32-bit build; the Windows program finds and uses it automatically.
Speed under wine on the development PC: about 0.79 M nodes/s (SSE4.1) and 0.53 M nodes/s (SSE2),
against 1.46 M nodes/s for the 64-bit Linux build. Not yet run on real Windows.

The program prefers the faster build. If a build cannot start on an older processor, the next
detected build is tried automatically and only then the built-in engine (tested with a fake
"AVX2" engine that exits at once). Windows crash dialogs are suppressed for engine processes.
The built-in engine remains as the fallback.
