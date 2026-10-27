' test_analysis.bas - full-game analysis with a real engine (built-in or Stockfish)
#include once "../src/analysis.bi"
#include once "../src/pgn.bi"
#include once "../src/i18n.bi"
#include once "testutil.bi"

Ch_Init()
I18n_Load(ExePath() & "/../data/lang")
Check(Abs(Ana_WinChance(0) - 50) < 0.01, "even position = 50%")
Check(Ana_WinChance(300) > 70 AndAlso Ana_WinChance(-300) < 30, "win chance curve")
CheckEq(Ana_EvalText(35), "+0.35", "eval text")
CheckEq(Ana_EvalText(-120), "-1.20", "eval text negative")

Dim As String eng = Environ("CHESSTEACHER_TEST_ENGINE")
#ifdef __FB_WIN32__
If eng = "" Then eng = ExePath() & "\..\engines\ctengine.exe"
#else
If eng = "" Then eng = ExePath() & "/../engines/ctengine"
#endif
Dim As UciEngine e
If Not (Eng_Start(e, eng) AndAlso Eng_WaitState(e, 1, 10000)) Then
    Check(False, "engine for analysis: " & eng)
    End Test_Finish("test_analysis")
End If
Print "  analysing with " & e.name
Dim As ChGame g
Dim As String em
Check(Pgn_ParseOne("1.e4 e5 2.Qh5 Nc6 3.Bc4 Nf6 4.Qxf7# 1-0", g, em), "parse game " & em)
Dim As AnaJob job
Ana_Start(job, g, 300)
Check(job.count = 8, "8 positions")
Dim As Double t0 = Timer
While job.state = ANA_RUNNING AndAlso Timer - t0 < 60
    Eng_Poll(e, Timer)
    Ana_Poll(job, e, g)
    Sleep 2, 1
Wend
Check(job.state = ANA_DONE, "analysis finished (state " & job.state & ")")
Check(job.moveN = 7, "7 moves analysed")
If job.moveN = 7 Then
    ' 3...Nf6?? allows Qxf7#
    Dim As AnaMove Ptr nf6 = @job.moves(5)
    CheckEq(nf6->san, "Nf6", "6th move is Nf6")
    Check(nf6->verdict = CLS_BLUNDER, "Nf6 is a blunder (class " & nf6->verdict & ", drop " & nf6->winDrop & ")")
    CheckEq(nf6->category, "allowsmate", "category: allows mate")
    Check(InStr(nf6->comment, "Qxf7#") > 0, "explanation shows Qxf7#: " & nf6->comment)
    Check(job.moves(6).verdict = CLS_BEST, "Qxf7# is the best move")
    Check(job.moves(6).whiteAfter >= ANA_MATECP - 500, "after mate: White's evaluation is mate")
    Check(Ana_Count(job, CLR_BLACK, CLS_BLUNDER) >= 1, "Black has a blunder")
    Check(Ana_Count(job, CLR_WHITE, CLS_BLUNDER) = 0, "White has no blunder")
    Dim As Long crit(Any)
    Check(Ana_CriticalMoments(job, crit(), 3) >= 1 AndAlso crit(0) <= 5, "critical moment found")
    Ana_Annotate(job, g)
    Dim As String out1 = Pgn_Export(g)
    Check(InStr(out1, "Nf6 $4") > 0, "annotated PGN marks ??: " & out1)
    Check(InStr(out1, "[%eval") > 0 AndAlso InStr(out1, "`") = 0, "evaluations in PGN, no markup")
    Dim As ChGame g2
    Check(Pgn_ParseOne(out1, g2, em), "annotated PGN parses again " & em)
End If
' cancellation
Dim As AnaJob j2
Ana_Start(j2, g, 2000)
For k As Long = 1 To 50
    Eng_Poll(e, Timer): Ana_Poll(j2, e, g): Sleep 2, 1
Next
Ana_Cancel(j2, e)
Check(j2.state = ANA_CANCELLED, "analysis can be cancelled")
Eng_WaitState(e, 1, 5000)
Check(e.state = ENG_READY, "engine ready again after cancel")
Eng_Quit(e)
End Test_Finish("test_analysis")
