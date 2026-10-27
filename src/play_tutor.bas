' play_tutor.bas - teaching mode in games against the computer (included by chessteacher.bas)
'
' While the player thinks, the engine analyses the position in the background (full strength,
' 3 lines): that gives the hints and a baseline evaluation. After the player's move the
' search is stopped, the new position is checked briefly, and a move that loses at least
' TUT_LOSS centipawns (or allows mate) is explained by the offline tutor. Guided mode warns
' at once and offers a takeback; the other modes collect the mistakes for the game summary.

Const TUT_LOSS = 150

Dim Shared As Long tutEvN
Dim Shared As String tutEvText(0 To 99)
Dim Shared As Long tutEvPly(0 To 99), tutEvLesson(0 To 99)
Dim Shared As String tutEvCat(0 To 99)

Sub Tutor_Reset()
    gPlay.tutPhase = TP_IDLE
    gPlay.tutNode = -1: gPlay.tutMoveNode = -1
    gPlay.tutBaseValid = 0
    gPlay.tutHintLevel = 0: gPlay.tutHintNode = -1
    gPlay.tutAskSq = -1: gPlay.tutAskDone = 0
    gPlay.tutNotes = "": gPlay.tutNotesNode = -1
    gPlay.tutLastOpening = ""
    gPlay.warnText = "": gPlay.warnLesson = -1
    gPlay.hintsUsed = 0
    tutEvN = 0
End Sub

Function Tutor_Active() As Boolean
    Return gPlay.mode = PM_ENGINE AndAlso gPlay.assist <> ASSIST_TOURNAMENT
End Function

' the opponent waits while the tutor checks the player's move
Function Tutor_Busy() As Boolean
    If Not Tutor_Active() Then Return False
    Return gPlay.tutPhase = TP_STOP OrElse gPlay.tutPhase = TP_CHECK OrElse gPlay.tutPhase = TP_WARN
End Function

Private Function TutLineScore(ByRef ln As EngLine) As Long
    If ln.isMate Then Return IIf(ln.score > 0, 100000 - ln.score * 10, -100000 - ln.score * 10)
    Return ln.score
End Function

Private Function FirstUci(ByRef pv As String) As String
    Dim As Long sp = InStr(pv, " ")
    Return IIf(sp > 0, Left(pv, sp - 1), pv)
End Function

' notes for the guided mode, computed once for each position where the player is to move
Private Sub Tutor_MakeNotes(ByVal node As Long)
    Dim As ChGame Ptr g = @gPlay.g
    Dim As ChPos Ptr p = @g->nodes(node).pos
    Dim As String n
    gPlay.tutAskSq = -1: gPlay.tutAskDone = 0
    If gPlay.assist <> ASSIST_GUIDED Then gPlay.tutNotes = "": gPlay.tutNotesNode = node: Exit Sub
    ' the opening and its plan (when it changes)
    If Game_Ply(*g, node) <= 20 Then
        Dim As String onm, opl
        If Tut_OpeningFor(Game_MainlineUCI(*g, node), IIf(gSet.lang = LANG_HE, 1, 0), onm, opl) Then
            If onm <> gPlay.tutLastOpening Then
                n &= "**" & TrF("tut.opening", onm) & "** " & opl & !"\n"
                gPlay.tutLastOpening = onm
            End If
        End If
    End If
    ' what did the computer's last move do?
    If node > 0 Then
        Dim As Long par = g->nodes(node).parent
        Dim As ChMove lm = g->nodes(node).mv
        Dim As String motif = Tut_Motif(g->nodes(par).pos, lm)
        n &= TrF("tut.last." & motif, "`" & g->nodes(node).san & "`") & !"\n"
    End If
    ' danger: a mate threat is told directly, a piece in danger is asked about
    Dim As Long mk
    Dim As String th = Tut_ThreatText(*p, mk)
    If th <> "" Then
        Dim As ChMove mm
        If Tut_MateInOne(*p, 1 - p->side, mm) Then
            n &= th & !"\n"
        Else
            gPlay.tutAskSq = mk
            n &= Tr("tut.ask.danger") & !"\n"
        End If
    ElseIf p->fullmove <= 12 Then
        ' opening advice
        Dim As Long me = p->side, back = IIf(me = CLR_WHITE, 0, 7), undeveloped = 0
        Dim As Long homes(0 To 3) = {1, 2, 5, 6}
        For i As Long = 0 To 3
            Dim As Long t = PieceType(p->sq(MakeSq(homes(i), back)))
            If p->sq(MakeSq(homes(i), back)) <> 0 AndAlso PieceColor(p->sq(MakeSq(homes(i), back))) = me AndAlso (t = PC_KNIGHT OrElse t = PC_BISHOP) Then undeveloped += 1
        Next
        Dim As Long canCastle = IIf(me = CLR_WHITE, p->castle And (CASTLE_WK Or CASTLE_WQ), p->castle And (CASTLE_BK Or CASTLE_BQ))
        If canCastle AndAlso undeveloped <= 2 Then
            n &= Tr("tut.tip.castle") & !"\n"
        ElseIf undeveloped >= 3 AndAlso p->fullmove >= 3 Then
            n &= Tr("tut.tip.develop") & !"\n"
        Else
            n &= Tr("tut.tip.checklist") & !"\n"
        End If
    Else
        n &= Tr("tut.tip.checklist") & !"\n"
    End If
    gPlay.tutNotes = RTrim(n, !"\n")
    gPlay.tutNotesNode = node
End Sub

Private Sub Tutor_AddEvent(ByVal ply As Long, ByRef txt As String, ByVal lesson As Long, ByRef cat1 As String)
    If tutEvN >= 100 Then Exit Sub
    tutEvPly(tutEvN) = ply
    tutEvText(tutEvN) = txt
    tutEvLesson(tutEvN) = lesson
    tutEvCat(tutEvN) = cat1
    tutEvN += 1
End Sub

Sub Tutor_Tick()
    If Not Tutor_Active() Then
        If gPlay.tutPhase = TP_PONDER AndAlso Eng_IsThinking(gEng) Then Eng_Stop(gEng)
        gPlay.tutPhase = TP_IDLE
        Exit Sub
    End If
    Dim As ChGame Ptr g = @gPlay.g
    Dim As Long endNode = Game_MainlineEnd(*g)
    Dim As Long humanToMove = IIf(g->nodes(endNode).pos.side = gPlay.humanSide AndAlso g->term = TERM_NONE, 1, 0)
    If gPlay.tutNotesNode <> endNode AndAlso humanToMove Then Tutor_MakeNotes(endNode)
    If gPlay.tutHintNode <> endNode Then gPlay.tutHintLevel = 0: gPlay.tutHintNode = endNode
    Select Case gPlay.tutPhase
    Case TP_IDLE
        If humanToMove AndAlso gEng.state = ENG_READY AndAlso gPlay.engSearching = 0 AndAlso gPlay.engMove = "" Then
            Eng_SetOption(gEng, "UCI_LimitStrength", "false")
            Eng_SetOption(gEng, "MultiPV", "3")
            gPlay.engPhase = 0        ' the opponent's settings are restored before its move
            If Pos_HasLegalMove(g->nodes(endNode).pos) AndAlso Eng_Go(gEng, Game_StartFEN(*g), Game_MainlineUCI(*g, endNode), LIM_INFINITE, 0) Then
                gPlay.tutNode = endNode
                gPlay.tutPhase = TP_PONDER
            End If
        End If
    Case TP_PONDER
        If endNode <> gPlay.tutNode Then
            ' the player moved (or took back): stop and keep the baseline of the old position
            gPlay.tutMoveNode = IIf(g->nodes(endNode).parent = gPlay.tutNode, endNode, -1)
            Eng_Stop(gEng)
            gPlay.tutPhase = TP_STOP
        ElseIf gEng.state <> ENG_THINKING Then
            gPlay.tutPhase = TP_IDLE
        End If
    Case TP_STOP
        If gEng.state = ENG_READY OrElse gEng.state = ENG_FAILED Then
            gPlay.tutBaseValid = IIf(gEng.lines(1).valid AndAlso gEng.state = ENG_READY, 1, 0)
            If gPlay.tutBaseValid Then
                gPlay.tutBestScore = TutLineScore(gEng.lines(1))
                gPlay.tutBestPv = gEng.lines(1).pv
                gPlay.tutBestUci = FirstUci(gEng.lines(1).pv)
            End If
            If gPlay.tutBaseValid AndAlso gPlay.tutMoveNode >= 0 AndAlso gPlay.tutMoveNode = Game_MainlineEnd(*g) AndAlso g->term = TERM_NONE Then
                If Eng_Go(gEng, Game_StartFEN(*g), Game_MainlineUCI(*g, gPlay.tutMoveNode), LIM_MOVETIME, 400) Then
                    gPlay.tutPhase = TP_CHECK
                Else
                    gPlay.tutPhase = TP_IDLE
                End If
            Else
                gPlay.tutPhase = TP_IDLE
            End If
        End If
    Case TP_CHECK
        If gEng.state = ENG_FAILED Then gPlay.tutPhase = TP_IDLE: Exit Sub
        If gEng.state = ENG_READY AndAlso gEng.searchDone Then
            gPlay.tutPhase = TP_IDLE
            If gEng.lines(1).valid = 0 OrElse gPlay.tutMoveNode <> Game_MainlineEnd(*g) Then Exit Sub
            Dim As Long after = -TutLineScore(gEng.lines(1))      ' back to the player's point of view
            Dim As Long loss = gPlay.tutBestScore - after
            Dim As Long replyMate = IIf(gEng.lines(1).isMate AndAlso gEng.lines(1).score > 0, 1, 0)
            Dim As Long alreadyLost = IIf(gPlay.tutBestScore < -600, 1, 0)
            ' a real mistake: a big loss while the game was not lost already, or allowing a mate
            If (loss >= TUT_LOSS AndAlso alreadyLost = 0) OrElse (replyMate <> 0 AndAlso gPlay.tutBestScore > -90000) Then
                Dim As Long par = g->nodes(gPlay.tutMoveNode).parent
                Dim As String cat1, why
                If gPlay.tutBestScore > 90000 AndAlso after < 90000 Then
                    ' a forced mate (several moves deep) was missed
                    cat1 = "missedmate"
                    Dim As ChMove bm
                    Dim As String bsan = gPlay.tutBestUci
                    If Mv_FromUCI(g->nodes(par).pos, gPlay.tutBestUci, bm) Then bsan = Mv_ToSAN(g->nodes(par).pos, bm)
                    why = TrF("tut.why.missedforcedmate", "`" & bsan & "`")
                Else
                    why = Tut_Explain(g->nodes(par).pos, g->nodes(gPlay.tutMoveNode).mv, gPlay.tutBestUci, gEng.lines(1).pv, replyMate, IIf(loss > 3000, 3000, loss), cat1)
                End If
                Dim As Long lesson = Course_LessonForMistake(cat1)
                Dim As Long ply = Game_Ply(*g, gPlay.tutMoveNode)
                Dim As ChPos Ptr pp = @g->nodes(par).pos
                Dim As String moveTxt = pp->fullmove & IIf(pp->side = CLR_WHITE, ".", "...") & g->nodes(gPlay.tutMoveNode).san
                Tutor_AddEvent(ply, "`" & moveTxt & "`: " & why, lesson, cat1)
                If gPlay.assist = ASSIST_GUIDED Then
                    gPlay.warnText = why
                    gPlay.warnLesson = lesson
                    gPlay.tutPhase = TP_WARN
                    gPlay.dlg = DLG_TUTORWARN
                    Audio_Play(SND_MISTAKE)
                End If
            End If
        End If
    End Select
End Sub

' guided question: the player clicks the piece that is in danger
Sub Tutor_BoardClick(ByVal sq As Long)
    If gPlay.assist <> ASSIST_GUIDED OrElse gPlay.tutAskSq < 0 OrElse gPlay.tutAskDone Then Exit Sub
    If sq = gPlay.tutAskSq Then
        gPlay.tutAskDone = 1
        Dim As Long mk
        gPlay.tutNotes &= !"\n" & Utf8_Encode(&h2714) & " " & Tut_ThreatText(*Game_Pos(gPlay.g), mk)
        Audio_Play(SND_SUCCESS)
    End If
End Sub

' marks and arrows from the tutor (hint levels, danger answer)
Sub Tutor_BoardMarks(ByRef bv As BoardView)
    If Not Tutor_Active() OrElse gPlay.tutPhase <> TP_PONDER Then Exit Sub
    If gPlay.tutAskDone AndAlso gPlay.tutAskSq >= 0 Then Bv_AddMark(bv, gPlay.tutAskSq, &h90E0453A, 1)
    If gPlay.tutHintLevel >= 2 AndAlso gEng.lines(1).valid Then
        Dim As ChMove m
        Dim As ChPos Ptr p = Game_Pos(gPlay.g)
        If gPlay.tutHintLevel = 2 Then
            If Mv_FromUCI(*p, FirstUci(gEng.lines(1).pv), m) Then Bv_AddMark(bv, m.from, &hA0E3C02B, 1)
        ElseIf gPlay.tutHintLevel = 3 Then
            For i As Long = 1 To 3
                If CBool(gEng.lines(i).valid <> 0) AndAlso Mv_FromUCI(*p, FirstUci(gEng.lines(i).pv), m) Then Bv_AddArrow(bv, m.from, m.dest, IIf(i = 1, &hB036A852, &hA04C8AD9))
            Next
        Else
            If Mv_FromUCI(*p, FirstUci(gEng.lines(1).pv), m) Then Bv_AddArrow(bv, m.from, m.dest, &hC036A852)
        End If
    End If
End Sub

Private Function AssistName(ByVal a As Long) As String
    Select Case a
    Case ASSIST_GUIDED: Return Tr("assist.guided")
    Case ASSIST_HINTS: Return Tr("assist.hints")
    Case ASSIST_INDEPENDENT: Return Tr("assist.independent")
    End Select
    Return Tr("assist.tournament")
End Function

' tutor box in the side panel; returns its height
Function Tutor_Panel(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal maxH As Long) As Long
    If gPlay.mode <> PM_ENGINE Then Return 0
    Dim As Long pad = Ui_S(10)
    Dim As String head = TrF("assist.badge", AssistName(gPlay.assist))
    Dim As ChPos Ptr p = Game_Pos(gPlay.g)
    Dim As Long humanToMove = IIf(p->side = gPlay.humanSide AndAlso gPlay.g.term = TERM_NONE AndAlso gPlay.g.cur = Game_MainlineEnd(gPlay.g), 1, 0)
    Dim As String body
    If gPlay.assist = ASSIST_GUIDED AndAlso humanToMove Then body = gPlay.tutNotes
    Dim As Long canHint = IIf((gPlay.assist = ASSIST_GUIDED OrElse gPlay.assist = ASSIST_HINTS) AndAlso humanToMove <> 0 AndAlso gPlay.tutPhase = TP_PONDER AndAlso gEng.lines(1).valid <> 0, 1, 0)
    If gPlay.tutHintLevel > 0 AndAlso canHint Then
        Dim As String ht = Tut_Hint(gPlay.tutHintLevel, *p, FirstUci(gEng.lines(1).pv), gEng.lines(1).pv)
        body &= IIf(body <> "", !"\n", "") & Utf8_Encode(&h2139) & " " & ht
    End If
    If gPlay.assist = ASSIST_INDEPENDENT Then body = Tr("assist.independent.desc")
    If gPlay.assist = ASSIST_TOURNAMENT Then body = Tr("assist.tournament.desc")
    Dim As Long bh = Ui_S(34)
    Dim As Long th = IIf(body <> "", Ui_TextHeight(body, FS_SMALL, w - 2 * pad), 0)
    Dim As Long h = Ui_S(30) + th + IIf(canHint, bh + Ui_S(8), 0) + pad
    If h > maxH Then h = maxH
    Cv_FillRoundRect(gCv, x, y, w, h, Ui_S(8), Col_Mix(gTheme.panelAlt, gTheme.accent, 0.10))
    Cv_PushClip(gCv, x, y, w, h)
    Ui_Label(x + pad, y + Ui_S(4), w - 2 * pad, Ui_S(24), head, FS_SMALL, gTheme.accent, ALIGN_START, FACE_BOLD)
    If body <> "" Then Ui_TextBlock(x + pad, y + Ui_S(28), w - 2 * pad, body, FS_SMALL, gTheme.text)
    If canHint Then
        Dim As String hl = IIf(gPlay.tutHintLevel >= 4, Tr("tut.hint.max"), TrF("tut.hint.button", Str(gPlay.tutHintLevel + 1)))
        If Ui_Button("tut.hint", Ui_MirX(x + pad, Ui_S(220), x, w), y + h - bh - Ui_S(6), Ui_S(220), bh, hl, BTN_NORMAL, IIf(gPlay.tutHintLevel < 4, 1, 0), Tr("tip.tuthint")) Then
            gPlay.tutHintLevel += 1
            gPlay.hintsUsed += 1
        End If
    End If
    Cv_PopClip(gCv)
    Return h
End Function

Function Tutor_Summary(ByRef lessonOut As Long) As String
    lessonOut = -1
    If gPlay.mode <> PM_ENGINE OrElse gPlay.assist = ASSIST_TOURNAMENT Then Return ""
    If tutEvN = 0 Then Return Tr("tut.sum.none")
    Dim As String s = TrF("tut.sum.count", Str(tutEvN))
    For i As Long = 0 To tutEvN - 1
        If i >= 3 Then s &= !"\n" & Utf8_Encode(&h2026): Exit For
        s &= !"\n" & Utf8_Encode(&h2022) & " " & tutEvText(i)
    Next
    ' the lesson linked most often
    Dim As Long best = -1, bestN = 0
    For i As Long = 0 To tutEvN - 1
        If tutEvLesson(i) < 0 Then Continue For
        Dim As Long c = 0
        For j As Long = 0 To tutEvN - 1
            If tutEvLesson(j) = tutEvLesson(i) Then c += 1
        Next
        If c > bestN Then bestN = c: best = tutEvLesson(i)
    Next
    lessonOut = best
    Return s
End Function
