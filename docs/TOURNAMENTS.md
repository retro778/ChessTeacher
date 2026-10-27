# Tournaments, opponent profiles and the training rating (milestone 7)

## Formats (`src/tournament.bas`, GUI-free, `tests/test_tournament`)
* **Round-robin / double round-robin.** Pairings by the circle method that underlies the Berger
  tables: one seat stays fixed, the others rotate; with an odd number of players the fixed seat is a
  bye. Colours: the fixed player alternates, the other boards alternate by board; over one cycle every
  player has at most one White more than Black (tested for 3-8 players). The second cycle of a double
  round-robin repeats all pairings with colours reversed.
* **Knockout.** Bracket size = next power of two; players are seeded by strength and placed in the
  standard order (seed 1 meets the lowest seed); the top seeds receive the byes. A match is two games
  with alternating colours; if level, single tiebreak games follow (up to four); if still level, the
  higher seed advances (documented simplification).
* **Swiss is not offered.** Correct Swiss pairing (FIDE Dutch system: score groups, colour
  preferences, float rules) is not implemented and verified, so the format is left out instead of
  offering an approximation.

## Standings
Round-robin: points; for exactly two tied players the direct encounter; Sonneborn-Berger (sum of the
final scores of beaten opponents plus half of those of drawn opponents); number of wins; starting
order. Knockout: stage reached, then points. The table shows the tie-break explanation.

## Simulated games
The learner's games are played on the board (tournament conditions: no hints, no takebacks, the
tournament's clock). Games between two computer opponents are **simulated**, never shown as played:
expected score `E = 1 / (1 + 10^((Sb - Sa) / 400))` from the players' nominal training strengths, a draw
share of `0.30 x (1 - |2E - 1|)`, and a reproducible random draw (seeded per tournament and game). They
are marked with ≈.

## Opponent profiles (`data/opponents.txt`)
Ten invented training characters (levels 1-10) - they do not imitate any real player. A profile has a
level, a style and favourite first moves:
* style changes only which of the level's **acceptable** candidate moves is preferred (a bonus inside
  the level's loss limit): *attack* prefers checks, captures and advances, *solid* chooses more
  consistently and likes castling and protected pieces, *space* likes central pawn advances and
  development. Levels that use the engine's `UCI_Elo` (6-9 with Stockfish) or full strength (10) play
  the engine's move, so the style has no effect there;
* the first move of each side can come from the profile (checked by the rules).

## Nominal level strengths and the training rating (`src/rating.bas`, `tests/test_rating`)
Each computer level has a nominal training strength: level 1 = 600, +250 per level (level 10 = 2850).
250 points mean an expected score of about 81 % for the stronger level, consistent with the small
measured samples in docs/ENGINE.md. These numbers are a program-internal scale - **not** Elo, FIDE or
online ratings.

The learner's training rating is computed from the history each time. Only games against the computer
**without assistance** count (independent practice or tournament conditions). After 5 such games the
first value is the performance rating (average opponent strength + 400 x (wins - losses) / games,
within ±400); later games update it like Elo with K = 40 up to 20 games ("provisional") and K = 20
afterwards. Fewer than 5 rated games: no number is shown.
