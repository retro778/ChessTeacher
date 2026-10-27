' rating.bas - local training rating from the game history
#include once "rating.bi"
#include once "history.bi"
#include once "tournament.bi"

Function Rating_Expected(ByVal ra As Long, ByVal rb As Long) As Double
    Return 1 / (1 + 10 ^ ((rb - ra) / 400.0))
End Function

' rated game entry: detail "engine <level> <colour> a<assist>" with assistance 2 or 3
Private Function RatedGame(ByRef h As HistEntry, ByRef level As Long, ByRef score As Double) As Boolean
    If h.kind <> "game" OrElse Left(h.detail, 7) <> "engine " Then Return False
    Dim As Long ap = InStr(h.detail, " a")
    If ap = 0 Then Return False
    If ValInt(Mid(h.detail, ap + 2)) < 2 Then Return False
    level = ValInt(Mid(h.detail, 8))
    Select Case h.result
    Case "win": score = 1
    Case "draw": score = 0.5
    Case "loss": score = 0
    Case Else: Return False
    End Select
    Return True
End Function

' The first RATING_MIN_GAMES games give a performance rating (average opponent strength plus
' 400 x (wins - losses) / games, at most 400 points away from the average); after that each game
' updates it the Elo way, with K = 40 while provisional and K = 20 afterwards.
' Returns False while there are too few rated games.
Function Rating_Compute(ByRef r As LearnerRating) As Boolean
    r.games = 0: r.value = 0: r.wins = 0: r.draws = 0: r.losses = 0
    Dim As Long sumOpp = 0
    Dim As Double sumScore = 0
    Dim As Double cur = 0
    For i As Long = 0 To Hist_Count() - 1
        Dim As Long lvl
        Dim As Double sc
        If Not RatedGame(*Hist_At(i), lvl, sc) Then Continue For
        Dim As Long opp = Level_Strength(lvl)
        r.games += 1
        If sc = 1 Then r.wins += 1 Else If sc = 0 Then r.losses += 1 Else r.draws += 1
        If r.games <= RATING_MIN_GAMES Then
            sumOpp += opp
            sumScore += sc
            If r.games = RATING_MIN_GAMES Then
                Dim As Double avg = sumOpp / r.games
                Dim As Double perf = avg + 400 * (2 * sumScore - r.games) / r.games
                If perf > avg + 400 Then perf = avg + 400
                If perf < avg - 400 Then perf = avg - 400
                cur = perf
            End If
        Else
            Dim As Long k = IIf(r.games <= RATING_PROVISIONAL, 40, 20)
            cur += k * (sc - Rating_Expected(CLng(cur), opp))
        End If
    Next
    If r.games < RATING_MIN_GAMES Then Return False
    r.value = CLng(cur)
    If r.value < 100 Then r.value = 100
    Return True
End Function
