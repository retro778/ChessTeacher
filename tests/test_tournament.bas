' test_tournament.bas - pairings, colours, simulation, tie-breaks, knockout, persistence
#include once "../src/tournament.bi"
#include once "../src/opponent.bi"
#include once "../src/storage.bi"
#include once "testutil.bi"

Ch_Init()
Dim As String em
Check(Prof_Load(ExePath() & "/../data/opponents.txt", em), "profiles load " & em)
Check(Prof_Count() = 10, "10 profiles")
For i As Long = 0 To Prof_Count() - 1
    Dim As OppProfile Ptr p = Prof_Get(i)
    Check(p->nm(0) <> "" AndAlso p->nm(1) <> "" AndAlso p->desc(0) <> "" AndAlso p->desc(1) <> "" AndAlso p->level >= 1 AndAlso p->level <= 10, "profile " & p->id & " complete")
    ' book moves must be legal where they are used
    Dim As ChPos ps
    Pos_SetStart(ps)
    Dim As ChMove m
    Check(Mv_FromUCI(ps, p->bookWhite, m), p->id & ": white book move legal")
    Pos_FromFEN(ps, "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1", em)
    Check(Mv_FromUCI(ps, p->bookE4, m), p->id & ": reply to e4 legal")
    Pos_FromFEN(ps, "rnbqkbnr/pppppppp/8/8/3P4/8/PPP1PPPP/RNBQKBNR b KQkq - 0 1", em)
    Check(Mv_FromUCI(ps, p->bookD4, m), p->id & ": reply to d4 legal")
    Pos_FromFEN(ps, "rnbqkbnr/pppppppp/8/8/2P5/8/PP1PPPPP/RNBQKBNR b KQkq - 0 1", em)
    Check(Mv_FromUCI(ps, p->bookOther, m), p->id & ": other reply legal")
Next
CheckEq(Prof_BookMove(*Prof_Get(Prof_Find("ben")), "e2e4"), "c7c6", "book reply")
CheckEq(Prof_BookMove(*Prof_Get(Prof_Find("ben")), "e2e4 c7c6"), "", "only the first move from the book")

' ---- round-robin pairings
Sub CheckRR(ByVal nOpp As Long, ByVal fmt As Long)
    Dim As String ids(0 To 9) = {"ari", "noa", "ben", "maya", "eli", "tal", "yael", "omer", "lior", "gal"}
    Dim As Tournament t
    Tour_Create(t, "t1", "Test", fmt, ids(), nOpp, 1000, 99)
    Dim As Long n = t.nPlayers, cyc = IIf(fmt = TF_DRR, 2, 1)
    Dim As Long expRounds = IIf(n Mod 2 = 0, n - 1, n) * cyc
    Check(t.rounds = expRounds, n & " players: " & expRounds & " rounds (" & t.rounds & ")")
    Check(t.nGames = cyc * n * (n - 1) \ 2, n & " players: game count")
    Dim As Long pairCount(0 To 15, 0 To 15), whites(0 To 15), games(0 To 15)
    Dim As Long ok1 = 1, perRound = 1, streak = 1
    For r As Long = 1 To t.rounds
        Dim As Long seen(0 To 15)
        For g As Long = 0 To t.nGames - 1
            If t.games(g).round <> r Then Continue For
            seen(t.games(g).white) += 1: seen(t.games(g).black) += 1
        Next
        For p As Long = 0 To n - 1
            If seen(p) > 1 Then perRound = 0
        Next
    Next
    For g As Long = 0 To t.nGames - 1
        With t.games(g)
            pairCount(.white, .black) += 1
            whites(.white) += 1
            games(.white) += 1: games(.black) += 1
        End With
    Next
    For a As Long = 0 To n - 1
        For b As Long = a + 1 To n - 1
            If cyc = 1 AndAlso pairCount(a, b) + pairCount(b, a) <> 1 Then ok1 = 0
            If cyc = 2 AndAlso (pairCount(a, b) <> 1 OrElse pairCount(b, a) <> 1) Then ok1 = 0
        Next
        If cyc = 1 AndAlso Abs(2 * whites(a) - games(a)) > 1 Then streak = 0
    Next
    Check(ok1, n & " players: every pair meets " & cyc & "x (with both colours in a double round-robin)")
    Check(perRound, n & " players: at most one game per player per round")
    If cyc = 1 Then Check(streak, n & " players: colours balanced (difference at most 1)")
End Sub
For k As Long = 2 To 7: CheckRR(k, TF_RR): Next
CheckRR(3, TF_DRR)

' ---- simulation
Dim As ULong rng = 7
Dim As Long w = 0, d = 0, l = 0
For k As Long = 1 To 2000
    Select Case Tour_SimResult(Level_Strength(6), Level_Strength(1), rng)
    Case "1-0": w += 1
    Case "1/2-1/2": d += 1
    Case Else: l += 1
    End Select
Next
Check(w > 1900, "much stronger player wins almost always (" & w & ")")
w = 0: d = 0: l = 0
For k As Long = 1 To 4000
    Select Case Tour_SimResult(1500, 1500, rng)
    Case "1-0": w += 1
    Case "1/2-1/2": d += 1
    Case Else: l += 1
    End Select
Next
Check(d > 1000 AndAlso d < 1400 AndAlso Abs(w - l) < 250, "equal players: about 30% draws, balanced (" & w & "/" & d & "/" & l & ")")
w = 0: d = 0: l = 0
For k As Long = 1 To 4000
    Select Case Tour_SimResult(Level_Strength(4), Level_Strength(3), rng)
    Case "1-0": w += 1
    Case "1/2-1/2": d += 1
    Case Else: l += 1
    End Select
Next
Dim As Single sc = (w + d / 2) / 4000
Check(sc > 0.76 AndAlso sc < 0.86, "one level stronger scores about 81% (" & sc & ")")

' ---- learner flow and standings (round-robin, 4 players)
Dim As String ids2(0 To 2) = {"ari", "ben", "eli"}
Dim As Tournament t
Tour_Create(t, "t2", "Spring cup", TF_RR, ids2(), 3, 1100, 5)
Dim As Long gi = Tour_NextLearnerGame(t)
Check(gi >= 0 AndAlso t.games(gi).round = 1, "learner plays in round 1")
' the other game of round 1 was simulated already
Dim As Long sim1 = 0
For g As Long = 0 To t.nGames - 1
    If t.games(g).round = 1 AndAlso t.games(g).simulated AndAlso t.games(g).result <> "" Then sim1 += 1
Next
Check(sim1 = 1, "computer game of round 1 simulated")
Dim As Long rounds = 0
While gi >= 0 AndAlso rounds < 10
    Tour_SetResult(t, gi, IIf(t.games(gi).white = 0, "1-0", "0-1"), "")
    gi = Tour_NextLearnerGame(t)
    rounds += 1
Wend
Check(rounds = 3 AndAlso t.status = TS_FINISHED, "three learner games, tournament finished")
Check(Tour_LearnerPlace(t) = 1, "3/3 wins the tournament")
Dim As TStanding st()
Tour_Standings(t, st())
Check(st(0).player = 0 AndAlso st(0).points = 3, "standings: learner first with 3 points")
' persistence
Dim As String ser = Tour_Serialize(t)
Dim As Tournament t2
Check(Tour_Parse(ser, t2) AndAlso Tour_Serialize(t2) = ser AndAlso t2.name = "Spring cup", "save/load round trip")
Dim As String dd = Test_TempDir("tournament")
Check(Tour_Save(t, dd) AndAlso Tour_Load(Path_Join(dd, "t2.dat"), t2) AndAlso t2.status = TS_FINISHED, "file round trip")

' ---- tie-breaks: hand-made results
Dim As Tournament tb
Tour_Create(tb, "t3", "Tiebreak", TF_RR, ids2(), 3, 1100, 1)
' overwrite all results: A=0 (learner), B=1, C=2, D=3
For g As Long = 0 To tb.nGames - 1: tb.games(g).result = "": Next
Sub SetRes(ByRef t As Tournament, ByVal a As Long, ByVal b As Long, ByRef scoreA As String)
    For g As Long = 0 To t.nGames - 1
        With t.games(g)
            If (.white = a AndAlso .black = b) OrElse (.white = b AndAlso .black = a) Then
                If scoreA = "1/2" Then
                    .result = "1/2-1/2"
                Else
                    .result = IIf((.white = a) = (scoreA = "1"), "1-0", "0-1")
                End If
            End If
        End With
    Next
End Sub
' 0 beats 1, 1 beats 2, 2 beats 0 (cycle), all beat 3: 0,1,2 have 2 points; SB equal; wins equal
SetRes(tb, 0, 1, "1"): SetRes(tb, 1, 2, "1"): SetRes(tb, 2, 0, "1")
SetRes(tb, 0, 3, "1"): SetRes(tb, 1, 3, "1"): SetRes(tb, 2, 3, "1")
Tour_Standings(tb, st())
Check(st(3).player = 3 AndAlso st(0).points = 2 AndAlso st(1).points = 2 AndAlso st(2).points = 2, "three players on 2 points, last has 0")
' now 0 draws with 3 instead: 0 has 1.5; 1 and 2 have 2 each -> head-to-head 1 beat 2
SetRes(tb, 0, 3, "1/2")
Tour_Standings(tb, st())
Check(st(0).player = 1 AndAlso st(1).player = 2 AndAlso st(2).player = 0, "direct encounter decides between two tied players")
' SB: 1 and 2 tied without direct game decided -> compare by Sonneborn-Berger
SetRes(tb, 1, 2, "1/2"): SetRes(tb, 0, 3, "1"): SetRes(tb, 2, 0, "1/2")
' points: 0: 1+0.5+1 = 2.5 ; 1: 0+0.5+1 = 1.5 ; 2: 0.5+0.5+1 = 2 ; 3: 0
Tour_Standings(tb, st())
Check(st(0).player = 0 AndAlso st(1).player = 2 AndAlso st(2).player = 1, "points order")

' ---- knockout
Dim As String ids3(0 To 4) = {"ari", "noa", "ben", "maya", "eli"}
Dim As Tournament ko
Tour_Create(ko, "t4", "Cup", TF_KO, ids3(), 5, 1000, 3)
Check(ko.nMatches = 7 AndAlso ko.rounds = 3, "6 players: bracket of 8, three stages")
Dim As Long byes = 0
For mi As Long = 0 To 3
    If ko.matches(mi).b < 0 Then byes += 1: Check(ko.matches(mi).winner = ko.matches(mi).a, "bye goes through")
Next
Check(byes = 2, "two byes for the top seeds")
' strongest player (eli, level 5) has a bye
Dim As Long eliIdx = -1
For p As Long = 0 To ko.nPlayers - 1
    If ko.players(p).profile = "eli" Then eliIdx = p
Next
Dim As Long eliBye = 0
For mi As Long = 0 To 3
    If ko.matches(mi).a = eliIdx AndAlso ko.matches(mi).b < 0 Then eliBye = 1
Next
Check(eliBye, "top seed gets a bye")
' play the learner's games: always draw -> tiebreak games, then the stronger seed goes through
gi = Tour_NextLearnerGame(ko)
Dim As Long kg = 0
While gi >= 0 AndAlso kg < 40
    Tour_SetResult(ko, gi, "1/2-1/2", "")
    gi = Tour_NextLearnerGame(ko)
    kg += 1
Wend
Check(kg >= 1 AndAlso kg <= 6 * 3, "learner's matches end (" & kg & " games)")
Check(ko.status = TS_FINISHED AndAlso Tour_KOWinner(ko) >= 0, "knockout finished with a winner")
' a drawn 2-game match goes to tiebreak games (more than 2 games in the learner's first match)
Dim As Long firstMatch = -1, mg = 0
For g As Long = 0 To ko.nGames - 1
    If (ko.games(g).white = 0 OrElse ko.games(g).black = 0) Then
        If firstMatch < 0 Then firstMatch = ko.games(g).match
        If ko.games(g).match = firstMatch Then mg += 1
    End If
Next
Check(mg = 6, "drawn match: 2 games + 4 tiebreak games, then the higher seed")
Dim As Tournament ko2
Check(Tour_Parse(Tour_Serialize(ko), ko2) AndAlso Tour_Serialize(ko2) = Tour_Serialize(ko), "knockout save/load")
End Test_Finish("test_tournament")
