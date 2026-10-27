' test_uci.bas - UCI client: handshake, searches, info parsing, cancellation, failures.
' Uses tests/fake_engine for failure cases and, if present, a real engine given in
' CHESSTEACHER_TEST_ENGINE (or engines/linux64/stockfish) for real searches.
#include once "../src/uci.bi"
#include once "testutil.bi"

Ch_Init()
#ifdef __FB_WIN32__
Dim Shared As String fake
fake = ExePath() & "\fake_engine.exe"
#else
Dim Shared As String fake
fake = ExePath() & "/fake_engine"
#endif

Function WaitSearch(ByRef e As UciEngine, ByVal ms As Long) As Boolean
    Dim As Double t0 = Timer
    Do
        Eng_Poll(e, Timer)
        If e.searchDone Then Return True
        If e.state = ENG_FAILED Then Return False
        If (Timer - t0) * 1000 > ms Then Return False
        Sleep 5, 1
    Loop
End Function

Const STARTFEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

' --- missing and non-executable files
Scope
    Dim As UciEngine e
    Check(Not Eng_Start(e, ExePath() & "/no_such_engine") AndAlso e.errKey = "eng.err.notfound", "missing engine reported")
    Eng_Quit(e)
    Check(Not Eng_Start(e, "") AndAlso e.errKey = "eng.err.nopath", "empty path reported")
    Eng_Quit(e)
End Scope

' --- normal fake engine
Scope
    SetEnviron("FAKE_ENGINE_MODE=normal")
    Dim As UciEngine e
    Check(Eng_Start(e, fake), "fake engine starts")
    Check(Eng_WaitState(e, 1, 5000), "handshake completes: " & e.errKey)
    CheckEq(e.name, "FakeEngine normal", "engine name parsed")
    Check(Eng_HasOption(e, "Hash") AndAlso Eng_OptionMax(e, "Hash", 0) = 64, "option parsed")
    Check(Eng_Go(e, STARTFEN, "e2e4 e7e5", LIM_MOVETIME, 100), "search started")
    Check(WaitSearch(e, 5000), "bestmove received")
    Dim As ChPos p
    Dim As String ek
    Pos_FromFEN(p, e.searchFen, ek)
    Dim As ChMove m
    Check(Mv_FromUCI(p, e.bestmove, m), "fake bestmove is legal: " & e.bestmove)
    Check(e.searchSide = CLR_WHITE, "side to move after moves")
    Check(e.lines(1).valid AndAlso e.lines(1).score = 12, "info line parsed")
    Eng_Quit(e)
    Check(e.state = ENG_OFF, "engine closed")
End Scope

' --- silent engine: handshake timeout
Scope
    SetEnviron("FAKE_ENGINE_MODE=silent")
    Dim As UciEngine e
    Eng_Start(e, fake)
    e.deadline = Timer + 1      ' shorten the 10 s limit for the test
    Check(Not Eng_WaitState(e, 1, 4000) AndAlso e.errKey = "eng.err.nouci", "silent engine times out: " & e.errKey)
    Eng_Quit(e)
End Scope

' --- crashing engine
Scope
    SetEnviron("FAKE_ENGINE_MODE=crash")
    Dim As UciEngine e
    Eng_Start(e, fake)
    Check(Eng_WaitState(e, 1, 5000), "crash engine handshake")
    Eng_Go(e, STARTFEN, "", LIM_MOVETIME, 100)
    Check(Not WaitSearch(e, 4000) AndAlso e.errKey = "eng.err.crashed", "crash detected: " & e.errKey)
    Eng_Quit(e)
End Scope

' --- illegal move must be caught by the caller's validation
Scope
    SetEnviron("FAKE_ENGINE_MODE=illegal")
    Dim As UciEngine e
    Eng_Start(e, fake)
    Eng_WaitState(e, 1, 5000)
    Eng_Go(e, STARTFEN, "", LIM_MOVETIME, 100)
    Check(WaitSearch(e, 4000), "illegal engine answers")
    Dim As ChPos p
    Dim As String ek
    Pos_FromFEN(p, STARTFEN, ek)
    Dim As ChMove m
    Check(Not Mv_FromUCI(p, e.bestmove, m), "illegal bestmove rejected by rules")
    CheckEq(Eng_PvToSan(STARTFEN, "e2e4 a1a1 e7e5", 10), "1.e4", "PV conversion stops at the illegal move")
    Eng_Quit(e)
End Scope

' --- engine ignoring stop: reported, killed, program continues
Scope
    SetEnviron("FAKE_ENGINE_MODE=nostop")
    Dim As UciEngine e
    Eng_Start(e, fake)
    Eng_WaitState(e, 1, 5000)
    Eng_Go(e, STARTFEN, "", LIM_INFINITE, 0)
    Eng_Stop(e)
    e.stopAt = Timer - 5.5     ' pretend the stop was sent long ago
    Check(Not WaitSearch(e, 3000) AndAlso e.errKey = "eng.err.timeout", "engine that ignores stop is detected")
    Dim As Double t0 = Timer
    Eng_Quit(e)
    Check(Timer - t0 < 3, "hung engine is shut down quickly")
End Scope

' --- score formatting (always White's point of view)
Scope
    Dim As EngLine L
    L.score = 35: L.isMate = 0
    CheckEq(Eng_ScoreText(L, CLR_WHITE), "+0.35", "score white to move")
    CheckEq(Eng_ScoreText(L, CLR_BLACK), "-0.35", "score black to move")
    L.score = 3: L.isMate = 1
    CheckEq(Eng_ScoreText(L, CLR_BLACK), "#-3", "black mates in 3")
    Check(Eng_ScoreWhite(L, CLR_WHITE) > 99000, "mate score large")
    CheckEq(Eng_PvToSan("r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3", "f1b5 a7a6 b5a4", 10), "3.Bb5 a6 4.Ba4", "PV to SAN")
    CheckEq(Eng_PvToSan("r1bqkbnr/pppp1ppp/2n5/1B2p3/4P3/5N2/PPPP1PPP/RNBQK2R b KQkq - 3 3", "a7a6 b5a4", 10), "3...a6 4.Ba4", "PV to SAN, black first")
End Scope

' --- real engine (optional)
Dim As String real = Environ("CHESSTEACHER_TEST_ENGINE")
#ifndef __FB_WIN32__
If real = "" Then real = ExePath() & "/../engines/linux64/stockfish"
#endif
If real <> "" AndAlso Proc_IsExecutable(real) Then
    Dim As UciEngine e
    Check(Eng_Start(e, real), "real engine starts")
    Check(Eng_WaitState(e, 1, 10000), "real engine handshake: " & e.errKey)
    Print "  real engine: " & e.name
    Eng_SetOption(e, "MultiPV", "3")
    Eng_NewGame(e)
    ' mate in one must be found
    Dim As String mfen = "6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1"
    Eng_Go(e, mfen, "", LIM_DEPTH, 8)
    Check(WaitSearch(e, 10000), "real engine search")
    CheckEq(e.bestmove, "d1d8", "mate in one found")
    Check(e.lines(1).isMate AndAlso e.lines(1).score = 1, "mate score reported")
    Check(e.lines(2).valid, "MultiPV 2nd line")
    ' infinite search can be cancelled quickly
    Eng_Go(e, STARTFEN, "", LIM_INFINITE, 0)
    Sleep 300, 1
    Eng_Poll(e, Timer)
    Check(e.state = ENG_THINKING, "infinite search running")
    Dim As Double t0 = Timer
    Eng_Stop(e)
    Check(WaitSearch(e, 3000), "stop returns bestmove")
    Check(Timer - t0 < 1.0, "stop is quick (" & Int((Timer - t0) * 1000) & " ms)")
    Dim As ChPos p
    Dim As String ek
    Pos_FromFEN(p, STARTFEN, ek)
    Dim As ChMove m
    Check(Mv_FromUCI(p, e.bestmove, m), "real bestmove legal")
    Eng_Quit(e)
Else
    Print "  (no real engine available - real-engine checks skipped)"
End If

End Test_Finish("test_uci")
