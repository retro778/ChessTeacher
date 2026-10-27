' probe.bas - development tool: prints the engine's top lines for positions (one FEN per line in a file)
' usage: tests/probe <file> [depth] [lines]
#include once "../src/uci.bi"
#include once "../src/rules.bi"
Ch_Init()
Dim As String eng = Environ("CHESSTEACHER_TEST_ENGINE")
If eng = "" Then eng = ExePath() & "/../engines/linux64/stockfish"
Dim As Long depth = IIf(Command(2) <> "", ValInt(Command(2)), 18), nl = IIf(Command(3) <> "", ValInt(Command(3)), 3)
Dim As UciEngine e
If Not (Eng_Start(e, eng) AndAlso Eng_WaitState(e, 1, 10000)) Then Print "no engine": End 1
Eng_SetOption(e, "MultiPV", Str(nl))
Dim As Long f = FreeFile
Open Command(1) For Input As #f
While Not Eof(f)
    Dim As String ln
    Line Input #f, ln
    ln = Trim(ln)
    If ln = "" OrElse Left(ln, 1) = "#" Then Print ln: Continue While
    Dim As ChPos p
    Dim As String em
    If Not Pos_FromFEN(p, ln, em) Then Print "BAD FEN: " & ln & " (" & em & ")": Continue While
    If Pos_Status(p) <> ST_NORMAL Then Print "STATUS " & Pos_Status(p) & ": " & ln: Continue While
    Eng_NewGame(e)
    Eng_Go(e, ln, "", LIM_DEPTH, depth)
    Dim As Double t0 = Timer
    Do
        Eng_Poll(e, Timer)
        If e.searchDone Then Exit Do
        If Timer - t0 > 60 Then Eng_Stop(e)
        Sleep 2, 1
    Loop
    Print ln
    For k As Long = 1 To nl
        If e.lines(k).valid Then Print "   " & Eng_ScoreText(e.lines(k), p.side) & "  " & Eng_PvToSan(ln, e.lines(k).pv, 6)
    Next
Wend
Close #f
Eng_Quit(e)
