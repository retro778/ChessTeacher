' test_opponent.bas - computer levels: level selection, move choice, real searches
#include once "../src/opponent.bi"
#include once "testutil.bi"

Ch_Init()

Sub AddOpt(ByRef e As UciEngine, ByRef nm As String, ByVal mn As Long, ByVal mx As Long)
    ReDim Preserve e.opts(0 To e.optN)
    e.opts(e.optN).nm = nm: e.opts(e.optN).mn = mn: e.opts(e.optN).mx = mx
    e.optN += 1
End Sub

' --- level selection depends on the engine's options
Scope
    Dim As UciEngine plain, sf
    AddOpt(plain, "MultiPV", 1, 16)
    AddOpt(sf, "MultiPV", 1, 256): AddOpt(sf, "UCI_LimitStrength", 0, 0): AddOpt(sf, "UCI_Elo", 1320, 3190)
    Dim As OppLevel lv
    Opp_GetLevel(1, plain, lv)
    Check(lv.mode = LVM_CHOICE AndAlso lv.multiPV >= 6, "level 1 uses the choice method")
    Opp_GetLevel(7, plain, lv)
    Check(lv.mode = LVM_CHOICE, "level 7 without UCI_Elo: choice method")
    Opp_GetLevel(7, sf, lv)
    Check(lv.mode = LVM_ELO AndAlso lv.elo = 1600, "level 7 with UCI_Elo: engine strength limit 1600")
    Opp_GetLevel(10, sf, lv)
    Check(lv.mode = LVM_FULL, "level 10: full strength")
    Dim As OppLevel a, b
    For L As Long = 1 To 8
        Opp_GetLevel(L, plain, a): Opp_GetLevel(L + 1, plain, b)
        Check(b.maxLoss < a.maxLoss AndAlso b.nodes > a.nodes, "level " & (L + 1) & " is stricter than level " & L)
    Next
    Dim As UciEngine noMpv
    Opp_GetLevel(2, noMpv, lv)
    Check(lv.multiPV = 1, "engine without MultiPV: single line")
End Scope

' --- move choice from synthetic search results
Scope
    Dim As UciEngine e
    AddOpt(e, "MultiPV", 1, 16)
    e.bestmove = "e2e4"
    Dim As String mv(1 To 4) = {"e2e4", "d2d4", "g1f3", "a2a4"}
    Dim As Long sc(1 To 4) = {40, 30, 10, -400}
    For i As Long = 1 To 4
        e.lines(i).valid = 1: e.lines(i).score = sc(i): e.lines(i).pv = mv(i) & " e7e5": e.lines(i).depth = 8
    Next
    Dim As ULong rng = 12345
    Dim As Long cnt(1 To 4)
    For k As Long = 1 To 2000
        Dim As String c = Opp_ChooseMove(e, 1, rng)
        For i As Long = 1 To 4
            If c = mv(i) Then cnt(i) += 1
        Next
    Next
    Check(cnt(1) > cnt(3), "better moves are chosen more often (" & cnt(1) & " vs " & cnt(3) & ")")
    Check(cnt(2) > 0 AndAlso cnt(3) > 0, "level 1 also plays weaker moves")
    Check(cnt(4) > 0, "level 1 can blunder (loss 440 <= 450)")
    For i As Long = 1 To 4: cnt(i) = 0: Next
    For k As Long = 1 To 2000
        Dim As String c = Opp_ChooseMove(e, 5, rng)
        For i As Long = 1 To 4
            If c = mv(i) Then cnt(i) += 1
        Next
    Next
    Check(cnt(4) = 0, "level 5 never plays the 440 cp blunder")
    Check(cnt(1) > cnt(3) * 2, "level 5 prefers the best move clearly (" & cnt(1) & " vs " & cnt(3) & ")")
    ' a mate is always taken from level 3
    e.lines(2).isMate = 1: e.lines(2).score = 2
    For k As Long = 1 To 50
        CheckEq(Opp_ChooseMove(e, 3, rng), "d2d4", "mate taken at level 3")
    Next
    e.lines(2).isMate = 0
    ' level 10 always plays the engine's best move
    Dim As UciEngine full
    full.bestmove = "g1f3"
    CheckEq(Opp_ChooseMove(full, 10, rng), "g1f3", "level 10 plays bestmove")
End Scope

' --- real searches with the built-in engine
#ifdef __FB_WIN32__
Dim As String eng = ExePath() & "\..\engines\ctengine.exe"
#else
Dim As String eng = ExePath() & "/../engines/ctengine"
#endif
If Proc_IsExecutable(eng) Then
    Dim As UciEngine e
    Check(Eng_Start(e, eng) AndAlso Eng_WaitState(e, 1, 5000), "built-in engine starts: " & e.errKey)
    Dim As String fen = "r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3"
    Dim As ULong rng = 7
    For L As Long = 1 To 10 Step 3
        Opp_Configure(e, L)
        Dim As Double t0 = Timer
        Check(Opp_StartSearch(e, L, fen, "", 300), "level " & L & " search starts")
        Do
            Eng_Poll(e, Timer)
            If e.searchDone OrElse e.state = ENG_FAILED Then Exit Do
            Sleep 2, 1
        Loop
        Dim As String c = Opp_ChooseMove(e, L, rng)
        Dim As ChPos p
        Dim As String ek
        Pos_FromFEN(p, fen, ek)
        Dim As ChMove m
        Check(Mv_FromUCI(p, c, m), "level " & L & " move is legal: " & c)
        Check(Timer - t0 < 3, "level " & L & " answers quickly (" & Int((Timer - t0) * 1000) & " ms)")
        If L < 10 Then Check(e.lines(2).valid, "level " & L & " has several candidate lines")
    Next
    Eng_Quit(e)
Else
    Print "  built-in engine not found at " & eng & " - skipped"
    Check(False, "built-in engine present")
End If

End Test_Finish("test_opponent")
