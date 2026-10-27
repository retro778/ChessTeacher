' analysis.bas - full-game analysis
#include once "analysis.bi"
#include once "tutor.bi"
#include once "i18n.bi"

' Winning chance (0..100) for the side whose evaluation is cp - the logistic curve widely used
' by online analysis tools (coefficient 0.00368208).
Function Ana_WinChance(ByVal cp As Long) As Single
    If cp > 2000 Then cp = 2000
    If cp < -2000 Then cp = -2000
    Return 50 + 50 * (2 / (1 + Exp(-0.00368208 * cp)) - 1)
End Function

' Endgame: little non-pawn material left; opening: the first 10 moves; otherwise middlegame.
Function Ana_Phase(ByRef p As ChPos, ByVal ply As Long) As Long
    Dim As Long mat = 0
    For s As Long = 0 To 63
        Dim As Long t = PieceType(p.sq(s))
        If t >= PC_KNIGHT AndAlso t <= PC_QUEEN Then mat += Piece_Value(t)
    Next
    If mat <= 26 Then Return PHASE_ENDGAME
    If ply < 20 Then Return PHASE_OPENING
    Return PHASE_MIDDLEGAME
End Function

Sub Ana_Start(ByRef job As AnaJob, ByRef g As ChGame, ByVal moveMs As Long)
    Dim As Long n = 1, nd = 0
    While g.nodes(nd).firstChild >= 0
        nd = g.nodes(nd).firstChild
        n += 1
    Wend
    job.count = n
    ReDim job.nodeOf(0 To n - 1)
    ReDim job.score(0 To n - 1)
    ReDim job.best(0 To n - 1)
    ReDim job.pv(0 To n - 1)
    ReDim job.depth(0 To n - 1)
    nd = 0
    For i As Long = 0 To n - 1
        job.nodeOf(i) = nd
        If i < n - 1 Then nd = g.nodes(nd).firstChild
    Next
    job.idx = 0
    job.searching = 0
    job.moveMs = moveMs
    job.moveN = 0
    Erase job.moves
    job.startFen = Game_StartFEN(g)
    job.errKey = ""
    job.state = IIf(n > 1, ANA_RUNNING, ANA_DONE)
End Sub

Function Ana_Progress(ByRef job As AnaJob) As Single
    If job.count <= 0 Then Return 1
    Return job.idx / job.count
End Function

Private Function LineToCp(ByRef ln As EngLine) As Long
    If ln.isMate Then
        If ln.score > 0 Then Return ANA_MATECP - ln.score * 10
        Return -ANA_MATECP - ln.score * 10
    End If
    Dim As Long s = ln.score
    If s > ANA_MATECP - 100 Then s = ANA_MATECP - 100
    If s < -(ANA_MATECP - 100) Then s = -(ANA_MATECP - 100)
    Return s
End Function

Sub Ana_Poll(ByRef job As AnaJob, ByRef e As UciEngine, ByRef g As ChGame)
    If job.state <> ANA_RUNNING Then Exit Sub
    If e.state = ENG_FAILED Then job.state = ANA_FAILED: job.errKey = e.errKey: Exit Sub
    If job.searching Then
        If e.searchDone AndAlso e.state = ENG_READY Then
            job.searching = 0
            If e.lines(1).valid Then
                job.score(job.idx) = LineToCp(e.lines(1))
                job.pv(job.idx) = e.lines(1).pv
                job.depth(job.idx) = e.lines(1).depth
            End If
            job.best(job.idx) = e.bestmove
            job.idx += 1
        Else
            Exit Sub
        End If
    End If
    ' positions whose value the rules decide need no search
    While job.idx < job.count
        Dim As ChPos Ptr p = @g.nodes(job.nodeOf(job.idx)).pos
        Dim As Long st = Pos_Status(*p)
        If st = ST_CHECKMATE Then
            job.score(job.idx) = -ANA_MATECP: job.best(job.idx) = "": job.idx += 1
        ElseIf st = ST_STALEMATE OrElse st = ST_DEAD Then
            job.score(job.idx) = 0: job.best(job.idx) = "": job.idx += 1
        Else
            Exit While
        End If
    Wend
    If job.idx >= job.count Then
        Ana_Finish(job, g)
        job.state = ANA_DONE
        Exit Sub
    End If
    If e.state = ENG_READY Then
        If Eng_Go(e, job.startFen, Game_MainlineUCI(g, job.nodeOf(job.idx)), LIM_MOVETIME, job.moveMs) Then job.searching = 1
    End If
End Sub

Sub Ana_Cancel(ByRef job As AnaJob, ByRef e As UciEngine)
    If CBool(job.state = ANA_RUNNING AndAlso job.searching <> 0) AndAlso Eng_IsThinking(e) Then Eng_Stop(e)
    If job.state = ANA_RUNNING Then job.state = ANA_CANCELLED
End Sub

Sub Ana_Finish(ByRef job As AnaJob, ByRef g As ChGame)
    Dim As Long n = job.idx - 1        ' moves whose before/after positions were both evaluated
    If n > job.count - 1 Then n = job.count - 1
    If n < 0 Then n = 0
    ReDim job.moves(0 To IIf(n > 0, n - 1, 0))
    job.moveN = n
    For i As Long = 1 To n
        Dim As AnaMove Ptr am = @job.moves(i - 1)
        Dim As Long nodeB = job.nodeOf(i - 1), nodeA = job.nodeOf(i)
        Dim As ChPos Ptr pb = @g.nodes(nodeB).pos
        Dim As ChMove mv = g.nodes(nodeA).mv
        am->node = nodeA
        am->ply = i
        am->mover = pb->side
        am->san = g.nodes(nodeA).san
        am->moveNo = pb->fullmove & IIf(pb->side = CLR_WHITE, ".", "...")
        am->evalBefore = job.score(i - 1)
        am->evalAfter = -job.score(i)
        am->whiteAfter = IIf(am->mover = CLR_WHITE, am->evalAfter, -am->evalAfter)
        am->bestUci = job.best(i - 1)
        Dim As ChMove bm
        am->bestSan = ""
        If Mv_FromUCI(*pb, am->bestUci, bm) Then am->bestSan = Mv_ToSAN(*pb, bm)
        am->bestLine = Tut_SanLine(*pb, job.pv(i - 1), 8)
        Dim As Long loss = am->evalBefore - am->evalAfter
        If loss < 0 Then loss = 0
        If loss > 1000 Then loss = 1000
        am->loss = loss
        am->winDrop = Ana_WinChance(am->evalBefore) - Ana_WinChance(am->evalAfter)
        If am->winDrop < 0 Then am->winDrop = 0
        Dim As Long played = IIf(Mv_ToUCI(mv) = am->bestUci, 1, 0)
        If played Then
            am->verdict = CLS_BEST
        ElseIf am->winDrop >= DROP_BLUNDER Then
            am->verdict = CLS_BLUNDER
        ElseIf am->winDrop >= DROP_MISTAKE Then
            am->verdict = CLS_MISTAKE
        ElseIf am->winDrop >= DROP_INACCURACY Then
            am->verdict = CLS_INACCURACY
        Else
            am->verdict = CLS_GOOD
        End If
        ' small centipawn differences are not called errors
        If am->verdict >= CLS_INACCURACY AndAlso loss < 30 Then am->verdict = CLS_GOOD
        ' a missed forced mate is at least a mistake
        If played = 0 AndAlso am->evalBefore >= ANA_MATECP - 500 AndAlso am->evalAfter < ANA_MATECP - 500 AndAlso am->verdict < CLS_MISTAKE Then am->verdict = CLS_MISTAKE
        am->phase = Ana_Phase(*pb, i - 1)
        am->category = "": am->comment = "": am->missedTactic = 0
        If am->verdict >= CLS_MISTAKE Then
            Dim As String cat1
            Dim As Long replyMate = IIf(job.score(i) >= ANA_MATECP - 500, 1, 0)
            If am->evalBefore >= ANA_MATECP - 500 AndAlso am->evalAfter < ANA_MATECP - 500 Then
                cat1 = "missedmate"
                am->comment = TrF("tut.why.missedforcedmate", "`" & am->bestSan & "`")
            Else
                am->comment = Tut_Explain(*pb, mv, am->bestUci, job.pv(i), replyMate, loss, cat1)
            End If
            am->category = cat1
            If Mv_FromUCI(*pb, am->bestUci, bm) Then
                Dim As String mo = Tut_Motif(*pb, bm)
                If mo = "mate" OrElse mo = "winmaterial" OrElse mo = "fork" Then am->missedTactic = 1
            End If
        End If
    Next
End Sub

Function Ana_Count(ByRef job As AnaJob, ByVal side As Long, ByVal verdict As Long) As Long
    Dim As Long n = 0
    For i As Long = 0 To job.moveN - 1
        If job.moves(i).mover = side AndAlso job.moves(i).verdict = verdict Then n += 1
    Next
    Return n
End Function

' average centipawn loss of one side (each move counted with at most 1000)
Function Ana_ACPL(ByRef job As AnaJob, ByVal side As Long) As Long
    Dim As Long n = 0, total = 0
    For i As Long = 0 To job.moveN - 1
        If job.moves(i).mover = side Then n += 1: total += job.moves(i).loss
    Next
    If n = 0 Then Return 0
    Return total \ n
End Function

' moves with the largest drops in winning chance (at least a mistake), in game order
Function Ana_CriticalMoments(ByRef job As AnaJob, idx() As Long, ByVal maxN As Long) As Long
    Dim As Long n = 0
    ReDim idx(0 To maxN)
    Dim As Long used(0 To IIf(job.moveN > 0, job.moveN - 1, 0))
    For k As Long = 1 To maxN
        Dim As Long bi = -1
        For i As Long = 0 To job.moveN - 1
            If used(i) = 0 AndAlso job.moves(i).verdict >= CLS_MISTAKE Then
                If bi < 0 OrElse job.moves(i).winDrop > job.moves(bi).winDrop Then bi = i
            End If
        Next
        If bi < 0 Then Exit For
        used(bi) = 1
        idx(n) = bi: n += 1
    Next
    ' game order
    For a As Long = 1 To n - 1
        Dim As Long b = a
        While b > 0 AndAlso idx(b - 1) > idx(b)
            Swap idx(b - 1), idx(b)
            b -= 1
        Wend
    Next
    Return n
End Function

Function Ana_EvalText(ByVal whiteCp As Long) As String
    If whiteCp >= ANA_MATECP - 500 Then Return "#" & ((ANA_MATECP - whiteCp) \ 10)
    If whiteCp <= -(ANA_MATECP - 500) Then Return "#-" & ((ANA_MATECP + whiteCp) \ 10)
    Dim As Long a = Abs(whiteCp)
    Return IIf(whiteCp > 0, "+", IIf(whiteCp < 0, "-", "")) & (a \ 100) & "." & Right("0" & (a Mod 100), 2)
End Function

' Writes the results into the game record: NAGs (?!, ?, ??), evaluations and better moves.
Sub Ana_Annotate(ByRef job As AnaJob, ByRef g As ChGame)
    For i As Long = 0 To job.moveN - 1
        With job.moves(i)
            Dim As String c = "[%eval " & Ana_EvalText(.whiteAfter) & "]"
            Select Case .verdict
            Case CLS_INACCURACY: g.nodes(.node).nags = "$6"
            Case CLS_MISTAKE: g.nodes(.node).nags = "$2"
            Case CLS_BLUNDER: g.nodes(.node).nags = "$4"
            End Select
            ' mistakes have an explanation that names the better move; inaccuracies get the line
            If .verdict >= CLS_INACCURACY AndAlso .bestSan <> "" AndAlso .comment = "" Then c &= " " & TrF("ana.pgn.better", .bestSan, .bestLine)
            If .comment <> "" Then c &= " " & .comment
            ' PGN comments carry no display markup
            Dim As Long q = InStr(c, "`")
            While q > 0
                c = Left(c, q - 1) & Mid(c, q + 1)
                q = InStr(c, "`")
            Wend
            ' keep existing comments
            If InStr(g.nodes(.node).comment, "[%eval") = 0 Then
                g.nodes(.node).comment = Trim(g.nodes(.node).comment & " " & c)
            End If
        End With
    Next
End Sub
