' uci.bas - UCI engine client
#include once "uci.bi"
#include once "fbthread.bi"

Private Sub Eng_Log(ByRef e As UciEngine, ByRef s As String)
    e.logTail &= s & !"\n"
    If Len(e.logTail) > 4000 Then e.logTail = Mid(e.logTail, Len(e.logTail) - 3000)
End Sub

Private Sub Eng_Send(ByRef e As UciEngine, ByRef s As String)
    Eng_Log(e, "> " & s)
    If Not Proc_Write(e.ph, s & !"\n") Then
        If e.state <> ENG_FAILED Then
            e.state = ENG_FAILED
            e.errKey = "eng.err.crashed"
            e.errDetail = "write failed"
        End If
    End If
End Sub

Private Sub ReaderThread(ByVal arg As Any Ptr)
    Dim As UciEngine Ptr e = arg
    Dim As UByte buf(0 To 4095)
    Dim As String partial
    Do
        Dim As Long n = Proc_Read(e->ph, @buf(0), 4096)
        If n <= 0 Then Exit Do
        Dim As String chunk = Space(n)
        For i As Long = 0 To n - 1: chunk[i] = buf(i): Next
        partial &= chunk
        Dim As Long p = InStr(partial, !"\n")
        While p > 0
            Dim As String ln = Left(partial, p - 1)
            If Right(ln, 1) = !"\r" Then ln = Left(ln, Len(ln) - 1)
            partial = Mid(partial, p + 1)
            MutexLock(e->mtx)
            If e->qN > UBound(e->q) Then ReDim Preserve e->q(0 To e->qN * 2 + 64)
            e->q(e->qN) = ln
            e->qN += 1
            MutexUnlock(e->mtx)
            p = InStr(partial, !"\n")
        Wend
        If Len(partial) > 65536 Then partial = ""      ' runaway output without newlines
    Loop
    MutexLock(e->mtx)
    e->readerDone = 1
    MutexUnlock(e->mtx)
End Sub

Private Sub Eng_Fail(ByRef e As UciEngine, ByRef key As String, ByRef detail As String)
    If e.state = ENG_FAILED Then Exit Sub
    e.state = ENG_FAILED
    e.errKey = key
    e.errDetail = detail
    Eng_Log(e, "! " & key & " " & detail)
    Proc_Kill(e.ph)
End Sub

Function Eng_Start(ByRef e As UciEngine, ByRef progPath As String) As Boolean
    If e.state <> ENG_OFF AndAlso e.state <> ENG_FAILED Then Eng_Quit(e)
    If e.reader Then Eng_Quit(e)
    e.path = progPath
    e.name = "": e.author = ""
    e.optN = 0: Erase e.opts
    e.qN = 0: ReDim e.q(0 To 63)
    e.readerDone = 0
    e.errKey = "": e.errDetail = ""
    e.bestmove = "": e.searchDone = 0
    e.logTail = ""
    e.searchCount = 0
    If progPath = "" Then
        e.state = ENG_FAILED: e.errKey = "eng.err.nopath"
        Return False
    End If
    If Not Proc_IsExecutable(progPath) Then
        e.state = ENG_FAILED: e.errKey = "eng.err.notfound": e.errDetail = progPath
        Return False
    End If
    Dim As String em
    If Not Proc_Start(e.ph, progPath, em) Then
        e.state = ENG_FAILED: e.errKey = "eng.err.start": e.errDetail = em
        Return False
    End If
    If e.mtx = 0 Then e.mtx = MutexCreate()
    e.reader = ThreadCreate(@ReaderThread, @e)
    e.state = ENG_STARTING
    e.deadline = Timer + 10
    e.stopSent = 0
    Eng_Send(e, "uci")
    Return True
End Function

Private Function Tok(ByRef s As String, w() As String) As Long
    Dim As Long n = 0, i = 0, L = Len(s)
    ReDim w(0 To 31)
    While i < L
        While i < L AndAlso (s[i] = 32 OrElse s[i] = 9): i += 1: Wend
        If i >= L Then Exit While
        Dim As Long j = i
        While j < L AndAlso s[j] <> 32 AndAlso s[j] <> 9: j += 1: Wend
        If n > UBound(w) Then ReDim Preserve w(0 To n * 2)
        w(n) = Mid(s, i + 1, j - i): n += 1
        i = j
    Wend
    Return n
End Function

Private Sub ParseOption(ByRef e As UciEngine, ByRef ln As String)
    Dim As Long pn = InStr(ln, " name "), pt = InStr(ln, " type ")
    If pn = 0 OrElse pt = 0 OrElse pt < pn Then Exit Sub
    Dim As EngOption o
    o.nm = Trim(Mid(ln, pn + 6, pt - pn - 6))
    Dim As String w()
    Dim As Long n = Tok(Mid(ln, pt + 1), w())
    For i As Long = 0 To n - 1
        Select Case w(i)
        Case "type": If i + 1 < n Then o.typ = w(i + 1)
        Case "default": If i + 1 < n Then o.def = w(i + 1)
        Case "min": If i + 1 < n Then o.mn = ValInt(w(i + 1))
        Case "max": If i + 1 < n Then o.mx = ValInt(w(i + 1))
        End Select
    Next
    If e.optN > UBound(e.opts) Then ReDim Preserve e.opts(0 To e.optN + 16)
    e.opts(e.optN) = o
    e.optN += 1
End Sub

Private Sub ParseInfo(ByRef e As UciEngine, ByRef ln As String)
    Dim As String w()
    Dim As Long n = Tok(ln, w())
    Dim As EngLine L
    Dim As Long mpv = 1, hasScore = 0, i = 1
    While i < n
        Select Case w(i)
        Case "string": Exit Sub
        Case "depth": i += 1: L.depth = ValInt(w(i))
        Case "seldepth": i += 1: L.selDepth = ValInt(w(i))
        Case "multipv": i += 1: mpv = ValInt(w(i))
        Case "nodes": i += 1: L.nodes = ValLng(w(i))
        Case "time": i += 1: L.timeMs = ValInt(w(i))
        Case "score"
            If i + 2 < n Then
                L.isMate = IIf(w(i + 1) = "mate", 1, 0)
                L.score = ValInt(w(i + 2))
                hasScore = 1
                i += 2
                If i + 1 < n AndAlso (w(i + 1) = "lowerbound" OrElse w(i + 1) = "upperbound") Then
                    L.bound = IIf(w(i + 1) = "lowerbound", 1, 2)
                    i += 1
                End If
            End If
        Case "pv"
            Dim As String pv
            For k As Long = i + 1 To n - 1
                pv &= IIf(pv = "", "", " ") & w(k)
            Next
            L.pv = pv
            i = n
        End Select
        i += 1
    Wend
    If hasScore = 0 OrElse L.pv = "" OrElse mpv < 1 OrElse mpv > ENG_MAXPV Then Exit Sub
    ' bound scores do not replace an exact line of the same depth
    If L.bound <> 0 AndAlso e.lines(mpv).valid AndAlso e.lines(mpv).depth >= L.depth Then Exit Sub
    L.valid = 1
    e.lines(mpv) = L
End Sub

Private Sub HandleLine(ByRef e As UciEngine, ByRef ln As String, ByVal now As Double)
    If Left(ln, 4) <> "info" Then Eng_Log(e, "< " & ln)
    If Left(ln, 8) = "id name " Then
        e.name = Mid(ln, 9)
    ElseIf Left(ln, 10) = "id author " Then
        e.author = Mid(ln, 11)
    ElseIf Left(ln, 7) = "option " Then
        ParseOption(e, ln)
    ElseIf Trim(ln) = "uciok" Then
        If e.state = ENG_STARTING Then
            For i As Long = 0 To e.pendN - 1: Eng_Send(e, e.pend(i)): Next
            e.pendN = 0
            Eng_Send(e, "isready")
            e.deadline = now + 15
        End If
    ElseIf Trim(ln) = "readyok" Then
        If e.state = ENG_STARTING Then e.state = ENG_READY
    ElseIf Left(ln, 5) = "info " Then
        If e.state = ENG_THINKING Then ParseInfo(e, ln)
    ElseIf Left(ln, 8) = "bestmove" Then
        Dim As String w()
        Dim As Long n = Tok(ln, w())
        e.bestmove = IIf(n >= 2, w(1), "")
        e.ponder = IIf(n >= 4 AndAlso w(2) = "ponder", w(3), "")
        If e.state = ENG_THINKING Then e.state = ENG_READY
        e.searchDone = 1
    End If
End Sub

Sub Eng_Poll(ByRef e As UciEngine, ByVal now As Double)
    If e.state = ENG_OFF OrElse e.mtx = 0 Then Exit Sub
    Dim As String got()
    Dim As Long n, done
    MutexLock(e.mtx)
    n = e.qN
    If n > 0 Then
        ReDim got(0 To n - 1)
        For i As Long = 0 To n - 1: got(i) = e.q(i): Next
        e.qN = 0
    End If
    done = e.readerDone
    MutexUnlock(e.mtx)
    For i As Long = 0 To n - 1
        HandleLine(e, got(i), now)
    Next
    If e.state = ENG_FAILED Then Exit Sub
    If done Then
        Eng_Fail(e, IIf(e.state = ENG_STARTING, "eng.err.nouci", "eng.err.crashed"), "")
        Exit Sub
    End If
    Select Case e.state
    Case ENG_STARTING
        If now > e.deadline Then Eng_Fail(e, "eng.err.nouci", "no uciok/readyok within the time limit")
    Case ENG_THINKING
        If e.stopSent Then
            If now > e.stopAt + 6 Then Eng_Fail(e, "eng.err.timeout", "no bestmove after stop")
        ElseIf e.deadline > 0 AndAlso now > e.deadline Then
            Eng_Send(e, "stop")
            e.stopSent = 1: e.stopAt = now
        End If
    End Select
End Sub

Function Eng_HasOption(ByRef e As UciEngine, ByRef nm As String) As Boolean
    For i As Long = 0 To e.optN - 1
        If LCase(e.opts(i).nm) = LCase(nm) Then Return True
    Next
    Return False
End Function

Function Eng_OptionMax(ByRef e As UciEngine, ByRef nm As String, ByVal def As Long) As Long
    For i As Long = 0 To e.optN - 1
        If LCase(e.opts(i).nm) = LCase(nm) Then Return e.opts(i).mx
    Next
    Return def
End Function

Function Eng_OptionMin(ByRef e As UciEngine, ByRef nm As String, ByVal def As Long) As Long
    For i As Long = 0 To e.optN - 1
        If LCase(e.opts(i).nm) = LCase(nm) Then Return e.opts(i).mn
    Next
    Return def
End Function

' Options are only sent for names the engine announced (others are ignored).
Sub Eng_SetOption(ByRef e As UciEngine, ByRef nm As String, ByRef v As String)
    Dim As String cmd = "setoption name " & nm & " value " & v
    If e.state = ENG_STARTING Then
        If e.pendN > UBound(e.pend) Then ReDim Preserve e.pend(0 To e.pendN + 16)
        e.pend(e.pendN) = cmd: e.pendN += 1
    ElseIf e.state = ENG_READY Then
        If Eng_HasOption(e, nm) Then Eng_Send(e, cmd)
    End If
End Sub

Sub Eng_NewGame(ByRef e As UciEngine)
    If e.state = ENG_READY Then Eng_Send(e, "ucinewgame")
End Sub

Private Function Eng_BeginSearch(ByRef e As UciEngine, ByRef fen As String, ByRef moves As String) As Boolean
    If e.state <> ENG_READY Then Return False
    For i As Long = 1 To ENG_MAXPV: e.lines(i).valid = 0: Next
    e.bestmove = "": e.ponder = ""
    e.searchDone = 0
    e.stopSent = 0
    e.searchFen = fen
    Dim As ChPos p
    Dim As String ek
    If Not Pos_FromFEN(p, fen, ek) Then Return False
    ' the side to move after the extra moves decides the score perspective
    If moves <> "" Then
        Dim As String w()
        Dim As Long n = Tok(moves, w())
        For i As Long = 0 To n - 1
            Dim As ChMove m
            If Not Mv_FromUCI(p, w(i), m) Then Return False
            Pos_MakeMove(p, m)
        Next
        e.searchFen = Pos_ToFEN(p)
    End If
    e.searchSide = p.side
    Eng_Send(e, "position fen " & fen & IIf(moves <> "", " moves " & moves, ""))
    Return True
End Function

Function Eng_Go(ByRef e As UciEngine, ByRef fen As String, ByRef moves As String, ByVal limitKind As Long, ByVal limitValue As Long) As Boolean
    If Not Eng_BeginSearch(e, fen, moves) Then Return False
    Dim As Double now = Timer
    Select Case limitKind
    Case LIM_DEPTH
        Eng_Send(e, "go depth " & limitValue)
        e.deadline = now + 120
    Case LIM_NODES
        Eng_Send(e, "go nodes " & limitValue)
        e.deadline = now + 120
    Case LIM_INFINITE
        Eng_Send(e, "go infinite")
        e.deadline = 0
    Case Else
        Eng_Send(e, "go movetime " & limitValue)
        e.deadline = now + limitValue / 1000 + 3
    End Select
    e.state = ENG_THINKING
    e.searchCount += 1
    Return True
End Function

Function Eng_GoClock(ByRef e As UciEngine, ByRef fen As String, ByRef moves As String, ByVal wtime As LongInt, ByVal btime As LongInt, ByVal winc As Long, ByVal binc As Long) As Boolean
    If Not Eng_BeginSearch(e, fen, moves) Then Return False
    Eng_Send(e, "go wtime " & wtime & " btime " & btime & " winc " & winc & " binc " & binc)
    Dim As LongInt mine = IIf(e.searchSide = CLR_WHITE, wtime, btime)
    e.deadline = Timer + mine / 1000 + 5
    e.state = ENG_THINKING
    e.searchCount += 1
    Return True
End Function

Sub Eng_Stop(ByRef e As UciEngine)
    If e.state = ENG_THINKING AndAlso e.stopSent = 0 Then
        Eng_Send(e, "stop")
        e.stopSent = 1
        e.stopAt = Timer
    End If
End Sub

Sub Eng_Quit(ByRef e As UciEngine)
    If e.state <> ENG_OFF Then
        If Proc_IsRunning(e.ph) Then
            If e.state = ENG_THINKING Then Proc_Write(e.ph, !"stop\n")
            Proc_Write(e.ph, !"quit\n")
            If Not Proc_WaitExit(e.ph, 800) Then Proc_Kill(e.ph)
        End If
    End If
    ' the reader ends when the process has gone (end of file on the pipe)
    If e.reader Then ThreadWait(e.reader): e.reader = 0
    Proc_Close(e.ph)
    If e.mtx Then MutexDestroy(e.mtx): e.mtx = 0
    e.state = ENG_OFF
End Sub

Function Eng_IsReady(ByRef e As UciEngine) As Boolean
    Return e.state = ENG_READY
End Function

Function Eng_IsThinking(ByRef e As UciEngine) As Boolean
    Return e.state = ENG_THINKING
End Function

' Synchronous helper (tests, engine check): waits until the engine is ready (or failed).
Function Eng_WaitState(ByRef e As UciEngine, ByVal wantReady As Long, ByVal timeoutMs As Long) As Boolean
    Dim As Double t0 = Timer
    Do
        Eng_Poll(e, Timer)
        If e.state = ENG_READY Then Return True
        If e.state = ENG_FAILED OrElse e.state = ENG_OFF Then Return False
        If (Timer - t0) * 1000 > timeoutMs Then Return False
        Sleep 5, 1
    Loop
End Function

' Score from White's point of view in centipawns (mate = +/-100000 minus distance).
Function Eng_ScoreWhite(ByRef ln As EngLine, ByVal sideToMove As Long) As Long
    Dim As Long s
    If ln.isMate Then
        s = IIf(ln.score > 0, 100000 - ln.score, -100000 - ln.score)
    Else
        s = ln.score
    End If
    If sideToMove = CLR_BLACK Then s = -s
    Return s
End Function

' "+0.35", "-1.20", "#3" (White mates), "#-2" (Black mates) - always White's point of view.
Function Eng_ScoreText(ByRef ln As EngLine, ByVal sideToMove As Long) As String
    If ln.isMate Then
        Dim As Long m = ln.score
        If sideToMove = CLR_BLACK Then m = -m
        If m = 0 Then Return "#0"
        Return "#" & m
    End If
    Dim As Long cp = IIf(sideToMove = CLR_BLACK, -ln.score, ln.score)
    Dim As String sgnTxt = IIf(cp > 0, "+", IIf(cp < 0, "-", ""))
    cp = Abs(cp)
    Return sgnTxt & (cp \ 100) & "." & Right("0" & (cp Mod 100), 2)
End Function

' Converts a UCI principal variation to SAN with move numbers; stops at the first illegal move.
Function Eng_PvToSan(ByRef fen As String, ByRef pv As String, ByVal maxMoves As Long) As String
    Dim As ChPos p
    Dim As String ek
    If Not Pos_FromFEN(p, fen, ek) Then Return ""
    Dim As String w()
    Dim As Long n = Tok(pv, w())
    Dim As String s
    For i As Long = 0 To n - 1
        If i >= maxMoves Then s &= " ...": Exit For
        Dim As ChMove m
        If Not Mv_FromUCI(p, w(i), m) Then Exit For
        If p.side = CLR_WHITE Then
            s &= IIf(s = "", "", " ") & p.fullmove & "." & Mv_ToSAN(p, m)
        ElseIf i = 0 Then
            s &= p.fullmove & "..." & Mv_ToSAN(p, m)
        Else
            s &= " " & Mv_ToSAN(p, m)
        End If
        Pos_MakeMove(p, m)
    Next
    Return s
End Function
