# Game analysis, daily plan and progress (milestone 5)

## Full-game analysis (`src/analysis.bas`, GUI-free)
* Every position of the main line is searched by the active engine (Stockfish if present, otherwise the
  built-in engine) with a fixed time per position: 0.25 s (quick, used by the report screen), 0.7 s or 2 s.
  Positions decided by the rules (mate, stalemate, dead position) are not searched. The analysis runs
  asynchronously (polled every frame) and can be stopped; the moves analysed so far are kept.
* Evaluations are converted to the mover's winning chance with the logistic curve
  `50 + 50 * (2 / (1 + exp(-0.00368208 * cp)) - 1)` (cp clamped to ±2000, mate = ±3000).
* Classification of a move by the drop in the mover's winning chance (percentage points):
  best move = the engine's choice; drop ≥ 20 blunder (??), ≥ 12 mistake (?), ≥ 6 inaccuracy (?!),
  otherwise good. Losses below 30 centipawns are never called errors, and a missed forced mate is at
  least a mistake. These thresholds are **heuristics** chosen for teaching beginners; they depend on
  the engine and the short search time and are not definitive verdicts. The report says so.
* Mistakes and blunders get an explanation and a category from the offline tutor (`Tut_Explain`:
  hanging piece, allows mate, missed mate, missed material win, fork, king safety, pawn, generic). The
  category links to the lesson that teaches it (`mistakes =` in the course files).
* Phases: endgame when the non-pawn material of both sides is at most 26 points, opening for the
  first 10 moves, otherwise middlegame.
* Critical moments: the up to 4 mistakes/blunders with the largest drops, in game order.
* Annotated PGN: NAGs `$6` `$2` `$4`, `[%eval ...]` comments (White's point of view), the better move
  with its line for inaccuracies and the tutor's explanation for mistakes. Display markup is removed.

## Where data comes from
* Finished games against the computer are archived in `<data>/games/*.pgn` and recorded in
  `<data>/history.dat` (date, kind, detail, result). The teaching mode's mistakes are recorded with
  their category; an analysis records mistakes only for archived games not yet counted
  (`CTMistakesRecorded`), so a game is never counted twice.
* Lessons, reviews, puzzle sessions, opening drills, placement tests, analyses and rest days are
  recorded in the history as well.

## Daily plan (`src/planner.bas`, `<data>/plan.dat`)
Built once per day for 10/20/30/60 minutes (setting `study_minutes`), in this order while time is left:
1. missed exercises whose review is due (Leitner boxes: 1, 3, 7, 14 days),
2. lessons whose review date has come (graded steps replayed; the result sets the next date),
3. move exercises from studied lessons — lessons that teach the most frequent mistake category of the
   last 30 days first, then weaker lessons, with a daily rotation,
4. the next lesson (about a third of the time),
5. an opening drill (20+ min; the opening rotates daily; White and Black alternate),
6. analysis of the last archived game if it was not analysed (20+ min),
7. a training game with the rest of the time.
Rest day and "later" only hide the plan; nothing is lost and there are no streaks.

## Adaptive computer level
`Hist_SuggestedLevel`: among the last up to 3 games at the current level, two wins suggest the next
level, two losses the previous one. The new-game dialog pre-selects the suggestion and says why; the
player can change it (setting `adapt_level`).

## Backup (`src/backup.bas`)
One checksummed file `<data>/backups/*.ctbackup` with settings, progress, history, plan, archived and
saved games. Restore checks the checksum and every file name (only known names, no paths), backs up the
current data first (`before_restore_*.ctbackup`) and then writes each file atomically. A damaged backup
changes nothing. `tests/test_backup` covers damage, path escapes and truncation.
