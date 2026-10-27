# Course data format (`data/course/*.txt`)

Plain UTF-8 text, loaded in file-name order. Lines starting with `#` are comments. Blocks start
with a keyword line; the following `key = value` lines belong to the block. Every text exists in
English (`.en`) and Hebrew (`.he`) - `tests/test_course` rejects missing languages. `\n` in a
value is a line break. In texts, chess notation goes between backticks (`` `Nf3` ``) so it stays
left-to-right in Hebrew, and `**bold**` marks key terms.

```
module A                     # id
title.en / title.he          desc.en / desc.he          requires = (module ids, optional)

lesson A5                    # or "test AT" for a module test (all steps graded, no hints)
title.en / title.he          objective.en / objective.he
requires = A1                # recommended prerequisites (lessons can still be opened)
topic = pieces               # skill topic (progress by topic, milestone 5)
mistakes = hanging fork      # tutor mistake categories this lesson teaches (links from games)

step text | square | move | choice | play
fen = <FEN> | start          # board (optional for text/choice)
marks = e4:g d5:r            # highlighted squares: g green, r red, b blue, y yellow
arrows = e2e4:g              labels = 1 (square names)       flip = 1
text.en / text.he            # the task or explanation (required)
hint.en / hint.he            # first hint (level 2 marks the piece, level 3 shows the solution)
ok.en / ok.he                wrong.en / wrong.he
wrong.<uci>.en / .he         # feedback for one specific wrong move, e.g. wrong.d4c5.en
graded = 1                   # counts for the lesson score
verify = best                # the expected move must be the engine's best and unique
verify = sound               # (strategy) every accepted move must stay within 0.7 pawns of the best
```

* **square**: `expect = d4 e4 d5 e5` - all listed squares must be clicked.
* **move**: `expect` = comma-separated alternatives. Each alternative is a move (UCI `e2e4` or
  SAN `Nf3`, `O-O`) or a pattern: `any`, `capture`, `check`, `mate`, `castle`, `promote`,
  `promote:q`, `to:e4`, `from:d2`, `safe` (the moved piece is not left hanging). Patterns combine
  with `+`: `from:d4+safe`, `check+safe`. Instead of `expect`, `line = e2e4 e7e5 g1f3` is a
  sequence: student move, automatic reply, student move ... The last move may list alternatives
  (`d8h8/d8d1`). With `verify = best` every student move of a line must be best and unique, and
  every automatic reply must be a sound defence (at most one pawn worse than the best reply).
* **choice**: `opt.en = A | B | C`, `opt.he = ...` (same number of options), `answer = 2`
  (1-based), `explain.en/.he` shown after answering.
* **play**: the learner plays the position out against the engine (full strength, 0.5 s per move).
  `goal = mate` (mate within `moves` of the learner's moves), `promote` (promote a pawn), `draw`
  (do not lose for `moves` moves, or reach a draw). Stalemate, losing the pawns or the opponent
  promoting end the attempt; "Start again" retries (half a point). The goal must be reachable:
  `test_course` checks a forced mate within the limit (depth 30), a holdable draw, or a clearly
  winning promotion position.
* Placement test items use `covers = A5 A6` (the lessons the item tests).

Scoring: a graded step gives 1 point when solved at the first try without hints, ½ after a wrong
try or a hint, 0 when the solution was shown or the step skipped. Pass mark: 70 %. Review dates:
below 70 % tomorrow, below 85 % in 3 days, otherwise 7 days (14 after repeated success).
Missed graded exercises are stored for spaced review (milestone 5).

Validation (`tests/test_course`): structure and both languages, unique ids, prerequisites exist
and have no cycles, valid FENs, every expectation matches at least one legal move, line moves are
legal, specific-feedback moves are legal and not correct answers, every lesson has practice and a
graded exercise, every move exercise has a showable solution, every `verify = best` answer is the
engine's best move with no other move about as good (within 80 cp, an equally fast mate, or another
clearly winning move), every `verify = sound` move keeps the evaluation, and every play-out goal is
reachable (Stockfish, or the built-in engine). Development tools: `tests/probe FILE [depth] [lines]`
prints the engine's top lines for FENs, `tests/fen "1.e4 e5 ..."` prints the FEN after moves.
