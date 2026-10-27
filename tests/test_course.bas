' test_course.bas - validates all course data: structure, both languages, legal positions
' and moves, solvable exercises; "verify = best" exercises are checked with an engine.
#include once "../src/course.bi"
#include once "../src/uci.bi"
#include once "../src/i18n.bi"
#include once "testutil.bi"

Ch_Init()
Dim As String root = ExePath() & "/.."
Dim As String em
Check(Course_Load(root & "/data/course", em), "course loads: " & em)
Dim As String errs()
Dim As Long ne = Course_Validate(errs())
For i As Long = 0 To ne - 1: Print "  " & errs(i): Next
Check(ne = 0, "course data valid (" & ne & " problems)")

Dim As Long nSteps = 0, nGraded = 0
For li As Long = 0 To Course_LessonCount() - 1
    Dim As CourseLesson Ptr L = Course_Lesson(li)
    nSteps += L->stepCount
    For s As Long = 0 To L->stepCount - 1
        Dim As CourseStep Ptr st = Course_Step(li, s)
        If st->graded Then nGraded += 1
        ' every move exercise has a solution the program can show
        If st->kind = STEP_MOVE AndAlso st->lineMoves = "" Then
            Dim As ChPos p
            Dim As ChMove m
            If Course_StepPos(*st, p) Then Check(Course_SolutionMove(*st, p, m), L->id & " step " & (s + 1) & ": solution exists")
        End If
    Next
Next
Print "  " & Course_ModuleCount() & " modules, " & Course_LessonCount() & " lessons, " & nSteps & " steps, " & nGraded & " graded"
Check(Course_LessonCount() >= 20, "at least 20 lessons")


' ---- engine helpers for "verify = best" ----
Dim Shared As Long vDepth = 16

Private Function LineCp(ByRef ln As EngLine) As Long
    If ln.isMate Then Return IIf(ln.score > 0, 100000 - ln.score, -100000 - ln.score)
    Return ln.score
End Function

Private Sub Search(ByRef e As UciEngine, ByRef p As ChPos)
    Eng_NewGame(e)
    ' Stockfish: fixed depth; the smaller built-in engine: a time limit
    If InStr(e.name, "Stockfish") Then
        Eng_Go(e, Pos_ToFEN(p), "", LIM_DEPTH, vDepth)
    Else
        Eng_Go(e, Pos_ToFEN(p), "", LIM_MOVETIME, 3000)
    End If
    Dim As Double t0 = Timer
    Do
        Eng_Poll(e, Timer)
        If e.searchDone OrElse e.state = ENG_FAILED Then Exit Do
        ' too slow: stop and wait for the answer, so it cannot be taken for the next item
        If Timer - t0 > 30 AndAlso e.stopSent = 0 Then Eng_Stop(e)
        If Timer - t0 > 45 Then Exit Do
        Sleep 2, 1
    Loop
End Sub

Private Function Accepted(ByRef st As CourseStep, ByRef p As ChPos, ByRef uci As String, ByRef lineTok As String) As Boolean
    Dim As ChMove m
    If Not Mv_FromUCI(p, uci, m) Then Return False
    If lineTok <> "" Then Return Course_LineTokMatches(lineTok, uci)
    Return Course_MatchMove(st, p, m)
End Function

' The answer must be the engine's best move, and no other move may be about as good:
' within 80 centipawns, as fast a mate, or also clearly winning (+5, unless the answer wins far more
' or the position is already won by 10 pawns).
Sub VerifyPos(ByRef e As UciEngine, ByRef p As ChPos, ByRef st As CourseStep, ByRef lineTok As String, ByRef where As String)
    Search(e, p)
    Check(Accepted(st, p, e.bestmove, lineTok), where & ": expected answer is the engine's best move (engine: " & e.bestmove & " " & Eng_ScoreText(e.lines(1), p.side) & ", expect " & IIf(lineTok <> "", lineTok, st.expect) & ")")
    If e.lines(2).valid Then
        Dim As String m2 = Left(e.lines(2).pv, InStr(e.lines(2).pv & " ", " ") - 1)
        If Not Accepted(st, p, m2, lineTok) Then
            Dim As Long c1 = LineCp(e.lines(1)), c2 = LineCp(e.lines(2))
            Dim As Long amb = 0
            If c2 >= c1 - 80 AndAlso Not (e.lines(1).isMate <> 0 AndAlso e.lines(2).isMate <> 0) Then amb = 1
            ' another mate counts only when it is as fast
            If e.lines(1).isMate AndAlso e.lines(2).isMate AndAlso e.lines(2).score > 0 AndAlso e.lines(2).score <= e.lines(1).score Then amb = 1
            If e.lines(1).isMate = 0 AndAlso c2 >= 500 AndAlso c1 - c2 < 300 AndAlso c1 < 1000 Then amb = 1
            Check(amb = 0, where & ": another move is about as good: " & m2 & " " & Eng_ScoreText(e.lines(2), p.side) & " (best " & e.bestmove & " " & Eng_ScoreText(e.lines(1), p.side) & ")")
        End If
    End If
End Sub

' mate: a forced mate within the move limit; draw: the defender is not lost; promote: clearly winning
Sub VerifyPlay(ByRef e As UciEngine, ByRef p As ChPos, ByRef st As CourseStep, ByRef where As String)
    Dim As Long d0 = vDepth
    ' long mates (rook mate: about 18 moves) need a deep search
    vDepth = IIf(st.goal = "mate", 30, 22)
    Search(e, p)
    vDepth = d0
    Dim As EngLine Ptr ln = @e.lines(1)
    Select Case st.goal
    Case "mate"
        Check(ln->isMate <> 0 AndAlso ln->score > 0 AndAlso ln->score <= st.maxMoves, where & ": mate within " & st.maxMoves & " moves is possible (engine: " & Eng_ScoreText(*ln, p.side) & ")")
    Case "draw"
        Check(ln->isMate = 0 AndAlso ln->score >= -150, where & ": the position can be held (engine: " & Eng_ScoreText(*ln, p.side) & ")")
    Case "promote"
        Check((ln->isMate <> 0 AndAlso ln->score > 0) OrElse ln->score >= 300, where & ": promotion position is winning (engine: " & Eng_ScoreText(*ln, p.side) & ")")
    End Select
End Sub

' "verify = sound" (strategy): every accepted move keeps the evaluation within 70 centipawns of the best
Sub VerifySound(ByRef e As UciEngine, ByRef p As ChPos, ByRef st As CourseStep, ByRef where As String)
    Search(e, p)
    Dim As Long c1 = LineCp(e.lines(1))
    Dim As ChMoveList ml
    Pos_GenLegal(p, ml)
    Dim As Long nAcc = 0
    For k As Long = 0 To ml.count - 1
        If Not Course_MatchMove(st, p, ml.m(k)) Then Continue For
        nAcc += 1
        Dim As ChPos q = p
        Pos_MakeMove(q, ml.m(k))
        If Pos_Status(q) <> ST_NORMAL Then Continue For
        Search(e, q)
        Dim As Long c = -LineCp(e.lines(1))
        Check(c >= c1 - 70, where & ": accepted move " & Mv_ToUCI(ml.m(k)) & " is not sound (" & c & " against best " & c1 & ")")
    Next
    Check(nAcc > 0, where & ": no legal move is accepted")
End Sub

' An automatic reply must be a sensible defence: at most 1 pawn worse than the best one
' (or any move when everything loses to mate).
Sub VerifyReply(ByRef e As UciEngine, ByRef p As ChPos, ByRef reply As String, ByRef where As String)
    Search(e, p)
    If e.bestmove = reply Then Exit Sub
    Dim As Long c1 = LineCp(e.lines(1)), cr = -999999
    For k As Long = 1 To 2
        If e.lines(k).valid AndAlso Left(e.lines(k).pv & " ", Len(reply) + 1) = reply & " " Then cr = LineCp(e.lines(k))
    Next
    If c1 <= -99000 Then Exit Sub
    Check(cr >= c1 - 100, where & ": reply " & reply & " is not a good defence (engine prefers " & e.bestmove & " " & Eng_ScoreText(e.lines(1), p.side) & ")")
End Sub

' play-out goals (no engine needed)
Scope
    Dim As CourseStep st
    Dim As ChPos s0, p1
    Dim As String rk, em
    st.kind = STEP_PLAY: st.goal = "mate": st.maxMoves = 3
    Pos_FromFEN(s0, "7k/8/6K1/8/8/8/5Q2/8 w - - 0 1", em)
    Pos_FromFEN(p1, "7k/6Q1/6K1/8/8/8/8/8 b - - 0 1", em)
    Check(Course_PlayStatus(st, s0, p1, CLR_WHITE, 1, rk) = 1 AndAlso rk = "play.ok.mate", "play: checkmate reaches the goal")
    Pos_FromFEN(p1, "7k/5Q2/6K1/8/8/8/8/8 b - - 0 1", em)
    Check(Course_PlayStatus(st, s0, p1, CLR_WHITE, 1, rk) = -1 AndAlso rk = "play.fail.stalemate", "play: stalemate fails a mate goal")
    Pos_FromFEN(p1, "7k/8/6K1/8/8/8/5Q2/8 b - - 0 1", em)
    Check(Course_PlayStatus(st, s0, p1, CLR_WHITE, 2, rk) = 0, "play: game goes on within the limit")
    Check(Course_PlayStatus(st, s0, p1, CLR_WHITE, 3, rk) = -1 AndAlso rk = "play.fail.toolong", "play: move limit reached")
    st.goal = "draw": st.maxMoves = 5
    Pos_FromFEN(s0, "8/8/8/8/8/k7/p7/2K5 w - - 0 1", em)
    Pos_FromFEN(p1, "8/8/8/8/8/k7/8/q1K5 w - - 0 1", em)
    Check(Course_PlayStatus(st, s0, p1, CLR_WHITE, 2, rk) = -1 AndAlso rk = "play.fail.opppromote", "play: opponent promotes, draw goal fails")
    Pos_FromFEN(p1, "8/8/8/8/8/k7/p7/K7 b - - 0 1", em)
    Check(Course_PlayStatus(st, s0, p1, CLR_WHITE, 5, rk) = 1 AndAlso rk = "play.ok.held", "play: position held for the moves")
    Pos_FromFEN(p1, "8/8/8/8/8/k7/8/2K5 b - - 0 1", em)
    Check(Course_PlayStatus(st, s0, p1, CLR_WHITE, 3, rk) = 1 AndAlso rk = "play.ok.draw", "play: dead position is a draw")
    st.goal = "promote": st.maxMoves = 6
    Pos_FromFEN(s0, "8/P7/8/8/8/8/k7/4K3 w - - 0 1", em)
    Pos_FromFEN(p1, "Q7/8/8/8/8/8/k7/4K3 b - - 0 1", em)
    Check(Course_PlayStatus(st, s0, p1, CLR_WHITE, 1, rk) = 1 AndAlso rk = "play.ok.promote", "play: promotion reaches the goal")
    Pos_FromFEN(p1, "8/8/8/8/8/8/k7/4K3 w - - 0 1", em)
    Check(Course_PlayStatus(st, s0, p1, CLR_WHITE, 2, rk) <> 1, "play: losing the pawn does not reach the goal")
End Scope

' engine verification
Dim As String eng = Environ("CHESSTEACHER_TEST_ENGINE")
#ifdef __FB_WIN32__
If eng = "" AndAlso Proc_IsExecutable(root & "\engines\win32\stockfish-19-x86-32-sse41-popcnt.exe") Then eng = root & "\engines\win32\stockfish-19-x86-32-sse41-popcnt.exe"
If eng = "" Then eng = root & "\engines\ctengine.exe"
#else
If eng = "" AndAlso Proc_IsExecutable(root & "/engines/linux64/stockfish") Then eng = root & "/engines/linux64/stockfish"
If eng = "" Then eng = root & "/engines/ctengine"
#endif
Dim As UciEngine e
If Proc_IsExecutable(eng) AndAlso Eng_Start(e, eng) AndAlso Eng_WaitState(e, 1, 10000) Then
    Print "  verifying with " & e.name
    Dim As Long nv = 0
    Eng_SetOption(e, "MultiPV", "2")
    For li As Long = 0 To Course_LessonCount() - 1
        Dim As CourseLesson Ptr L = Course_Lesson(li)
        For s As Long = 0 To L->stepCount - 1
            Dim As CourseStep Ptr st = Course_Step(li, s)
            Dim As ChPos p
            Dim As String where = L->id & " step " & (s + 1)
            ' play-out goals are always checked: the goal must be reachable against the best defence
            If st->kind = STEP_PLAY AndAlso Course_StepPos(*st, p) Then
                VerifyPlay(e, p, *st, where)
                nv += 1
                Continue For
            End If
            If st->verify = 0 OrElse st->kind <> STEP_MOVE Then Continue For
            If Not Course_StepPos(*st, p) Then Continue For
            If st->verify = 2 Then
                VerifySound(e, p, *st, where)
            ElseIf st->lineMoves = "" Then
                VerifyPos(e, p, *st, "", where)
            Else
                ' every student move of the line is checked; replies must be sound defences
                Dim As String lm = Trim(st->lineMoves) & " "
                Dim As Long a2 = 1, k = 0
                While a2 <= Len(lm)
                    Dim As Long b2 = InStr(a2, lm, " ")
                    Dim As String w = Mid(lm, a2, b2 - a2)
                    a2 = b2 + 1
                    If w = "" Then Continue While
                    If k Mod 2 = 0 Then
                        VerifyPos(e, p, *st, w, where & " move " & (k \ 2 + 1))
                    Else
                        VerifyReply(e, p, w, where & " reply " & (k \ 2 + 1))
                    End If
                    Dim As ChMove m
                    If Not Mv_FromUCI(p, Course_LineFirst(w), m) Then Exit While
                    Pos_MakeMove(p, m)
                    k += 1
                Wend
            End If
            nv += 1
        Next
    Next
    Print "  " & nv & " exercises verified by the engine"
    Eng_Quit(e)
Else
    Print "  no engine available - engine verification skipped"
End If

End Test_Finish("test_course")
