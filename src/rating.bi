' rating.bi - local training rating (GUI-free). Computed from the history each time: only games
' against the computer without assistance (independent practice or tournament conditions) count.
' It is measured against the program's nominal level strengths - not an Elo, FIDE or online rating.
#pragma once

Const RATING_MIN_GAMES = 5        ' fewer rated games: no number is shown
Const RATING_PROVISIONAL = 20     ' fewer rated games: shown as provisional

Type LearnerRating
    games As Long
    value As Long
    wins As Long
    draws As Long
    losses As Long
End Type

Declare Function Rating_Compute(ByRef r As LearnerRating) As Boolean
Declare Function Rating_Expected(ByVal ra As Long, ByVal rb As Long) As Double
