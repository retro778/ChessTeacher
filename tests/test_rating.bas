' test_rating.bas - local training rating
#include once "../src/rating.bi"
#include once "../src/history.bi"
#include once "../src/tournament.bi"
#include once "testutil.bi"

Hist_Reset()
Dim As LearnerRating r
Check(Not Rating_Compute(r), "no games: no rating")
For k As Long = 1 To 4: Hist_Add("game", "engine 3 white a3", "win", ""): Next
Check(Not Rating_Compute(r) AndAlso r.games = 4, "4 games: still no rating")
' assisted games do not count
Hist_Add("game", "engine 3 white a0", "win", "")
Hist_Add("game", "engine 3 white", "win", "")
Check(Not Rating_Compute(r), "assisted / old entries are not rated")
Hist_Add("game", "engine 3 black a2", "draw", "")
Check(Rating_Compute(r) AndAlso r.games = 5, "5 rated games: rating shown")
' 4.5/5 against level 3 (1100): performance = 1100 + 400*(9-5)/5 = 1420
Check(r.value = 1420, "performance rating after 5 games (" & r.value & ")")
' losses afterwards lower it
Dim As Long v0 = r.value
Hist_Add("game", "engine 3 white a3", "loss", "")
Rating_Compute(r)
Check(r.value < v0 AndAlso r.value > v0 - 41, "a loss lowers the rating by at most K=40")
' long-run: playing a level with 50% keeps the rating near that level
Hist_Reset()
For k As Long = 1 To 40
    Hist_Add("game", "engine 5 white a3", IIf(k Mod 2 = 0, "win", "loss"), "")
Next
Rating_Compute(r)
Check(Abs(r.value - Level_Strength(5)) < 120, "50% against level 5 stays near " & Level_Strength(5) & " (" & r.value & ")")
Check(r.wins = 20 AndAlso r.losses = 20, "win/loss counts")
Check(Abs(Rating_Expected(1500, 1500) - 0.5) < 0.001 AndAlso Rating_Expected(1850, 1600) > 0.8, "expected score")
End Test_Finish("test_rating")
