# Famous games format (`data/games/*.txt`)

One game per file (UTF-8). Keys `key = value`; texts in English (`.en`) and Hebrew (`.he`).

```
game opera                       # id
title.en / title.he
white = Paul Morphy              black = ...
event.en / event.he              date = 1858 (or 1907.12.26)
result = 1-0 | 0-1 | 1/2-1/2     school = romantic | classical | hypermodern | modern
opening.en / opening.he
source = <URL of the published score that was checked>
checked = 2026-10-27             # date of the check
srcnote.en / srcnote.he          # optional: doubts about the score (both languages if present)
intro.en / intro.he              # original introduction
moves = 1.e4 e5 2.Nf3 ... 1-0    # SAN, one line
note.<label>.en / .he            # comment after the move <label>, e.g. note.16w, note.25b
guess.<label>.en / .he           # guess-the-move point: the learner plays move <label>; text = hint
q.<label>.text.en / .he          # critical-position question asked before move <label>
q.<label>.opt.en / .he           # "A | B | C"
q.<label>.answer = 1             # 1-based
q.<label>.explain.en / .he
```

Labels are the move number and the mover: `12w` = White's 12th move, `25b` = Black's 25th move.

`tests/test_famous` (and the app at start-up, into the log) checks: every move is legal and the
whole score was read, the result matches, a score ending with `#` really ends in mate (and the mate
matches the result), every label exists in the game, both languages are present, questions have
matching options and a valid answer, and there is at least one guess point.

Scores are facts and were checked against the named source; all commentary, questions and hints are
original to Chess Teacher (no annotations were copied). When sources disagree, the note says so.
