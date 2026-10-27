# Ruleset implemented by Chess Teacher

Reference: FIDE Laws of Chess (handbook, version effective 1 January 2023), standard chess
(no Chess960). Only `src/rules.bas` decides legality; language models and the engine never do.

## Moves (FIDE art. 3)
* All piece moves, captures, pawn double step, **en passant** (only immediately after the double step),
  **castling** both sides (king and rook unmoved — tracked as castling rights; squares between empty;
  king not in check, not passing through or landing on an attacked square), **promotion** to queen,
  rook, bishop or knight.
* A move is legal only if the own king is not in check afterwards (includes pinned pieces and the
  rare horizontal pin of en passant captures — tested).
* Verified by perft against the published reference values of 9 standard positions (`tests/test_rules`).

## End of game
| Situation | Handling | FIDE |
|-----------|----------|------|
| Checkmate | game ends immediately; takes precedence over draws | 5.1.1, 9.6 |
| Stalemate | draw, automatic | 5.2.1 |
| Dead position | draw, automatic — detected cases listed below | 5.2.2 |
| Resignation | loss for the resigning side | 5.1.2 |
| Agreed draw | offer + acceptance (two-player mode) | 5.2.3, 9.1 |
| Threefold repetition | **claim** by the player to move when the current position has occurred 3 times | 9.2 |
| Fifty-move rule | **claim** after 100 half-moves without capture or pawn move | 9.3 |
| Fivefold repetition | automatic draw | 9.6.1 |
| Seventy-five-move rule | automatic draw after 150 half-moves, unless the last move mated | 9.6.2 |
| Flag fall | loss, but a **draw** if the opponent cannot checkmate by any legal sequence | 6.9 |

**Same position** (repetition): same pieces on the same squares, same side to move, same castling
rights, and the same en passant possibility — the en passant square only counts if an en passant
capture is actually legal (art. 9.2.3).

**Claims:** the program allows a claim in the current position. The FIDE option of claiming by
announcing a move that *will* produce the repetition / 50th move is not offered separately; the
player can make the move and claim on the next turn of their own, or the opponent can claim.

## Dead positions detected
* king against king;
* king and a single bishop or a single knight against a lone king;
* any number of bishops (either side) with all bishops on squares of one colour and no other pieces.

For flag-fall adjudication a side is treated as unable to mate when it has only its king; or only
bishops all of one square colour while the opponent has nothing that could block on the other
colour; or a single knight/bishop against a lone king. In every unclear case the program assumes
that mate is possible (so a flag fall loses).

**Not detected** (documented limitation): positions that are dead because of locked pawn chains or
other blockades; such games can end by agreement or the fifty/seventy-five-move rules.

## Clocks
Fischer increment: the increment is added after each completed move. The clocks start with the
first move. A flag fall is checked continuously; a game already finished (mate etc.) is never
changed by a later flag fall.
