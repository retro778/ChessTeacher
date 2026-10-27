' scr_report.bas - full-game analysis and post-game report (included by chessteacher.bas)

Dim Shared As ChGame repG
Dim Shared As AnaJob repJob
Dim Shared As BoardView repBv
Dim Shared As Long repSel = -1, repSide = -1, repRecorded, repFromScreen
Dim Shared As String repFile, repTitle
Dim Shared As Long repSpeed = 1

' Opens the report for a game. playerSide: the side the learner played (-1 = both / unknown).
Sub Report_Open(ByRef g As ChGame, ByVal playerSide As Long, ByRef archiveFile As String)
    Game_CopyFrom(repG, g)
    Game_GoTo(repG, Game_MainlineEnd(repG))
    repSide = playerSide
    repFile = archiveFile
    repSel = -1
    repRecorded = IIf(Game_GetTag(repG, "CTAnalysed") = "1", 1, 0)
    Bv_Init(repBv)
    repBv.interactive = 0
    repBv.flipped = IIf(playerSide = CLR_BLACK, 1, 0)
    Dim As String wn = Game_GetTag(repG, "White"), bn = Game_GetTag(repG, "Black")
    If wn = "" OrElse wn = "?" Then wn = Side_Name(CLR_WHITE)
    If bn = "" OrElse bn = "?" Then bn = Side_Name(CLR_BLACK)
    repTitle = wn & " - " & bn & "  " & repG.result
    ' the engine is used for the analysis only
    If Eng_IsThinking(gEng) Then Eng_Stop(gEng)
    gPlay.anaSearching = 0: gPlay.anaConfigured = 0: gPlay.engPhase = 0: gPlay.engSearching = 0
    gPlay.tutPhase = TP_IDLE
    EngMgr_Ensure()
    repJob.state = ANA_IDLE
    repFromScreen = gScreen
End Sub

Private Sub Report_StartAnalysis()
    Dim As Long ms(0 To 2) = {250, 700, 2000}
    Ana_Start(repJob, repG, ms(repSpeed))
End Sub

Private Function VerdictMark(ByVal v As Long) As String
    Select Case v
    Case CLS_INACCURACY: Return "?!"
    Case CLS_MISTAKE: Return "?"
    Case CLS_BLUNDER: Return "??"
    End Select
    Return ""
End Function

Private Function VerdictName(ByVal v As Long) As String
    Select Case v
    Case CLS_BEST: Return Tr("rep.v.best")
    Case CLS_INACCURACY: Return Tr("rep.v.inaccuracy")
    Case CLS_MISTAKE: Return Tr("rep.v.mistake")
    Case CLS_BLUNDER: Return Tr("rep.v.blunder")
    End Select
    Return Tr("rep.v.good")
End Function

Private Function VerdictCol(ByVal v As Long) As ULong
    Select Case v
    Case CLS_INACCURACY: Return gTheme.warn
    Case CLS_MISTAKE: Return &hFFD9822B
    Case CLS_BLUNDER: Return gTheme.danger
    End Select
    Return gTheme.good
End Function

' records the analysis in the history (once per archived game of the learner)
Private Sub Report_Record()
    If repRecorded OrElse repJob.state <> ANA_DONE Then Exit Sub
    repRecorded = 1
    Hist_Add("analysis", IIf(repFile <> "", repFile, "game"), Str(repJob.moveN))
    ' only the learner's archived games count (a loaded PGN may be analysed many times)
    If repSide >= 0 AndAlso repFile <> "" AndAlso Game_GetTag(repG, "CTMistakesRecorded") <> "1" Then
        For i As Long = 0 To repJob.moveN - 1
            If repJob.moves(i).mover = repSide AndAlso repJob.moves(i).verdict >= CLS_MISTAKE AndAlso repJob.moves(i).category <> "" Then
                Hist_Add("mistake", repJob.moves(i).category, "analysis")
            End If
        Next
    End If
    Hist_Save()
    ' mark the archived file as analysed
    If repFile <> "" Then
        Game_SetTag(repG, "CTAnalysed", "1")
        Game_SetTag(repG, "CTMistakesRecorded", "1")
        Dim As ChGame ann
        Game_CopyFrom(ann, repG)
        Ana_Annotate(repJob, ann)
        Store_WriteAtomic(Path_Join(Path_Join(App_DataDir(), "games"), repFile), Pgn_Export(ann))
    End If
    ' plan: analysis done
    For k As Long = 0 To gPlan.n - 1
        If gPlan.items(k).kind = PI_ANALYSE Then gPlan.items(k).done = 1
    Next
    Plan_Save()
End Sub

Private Sub Report_Graph(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long)
    Cv_FillRoundRect(gCv, x, y, w, h, Ui_S(6), gTheme.inputBg)
    Cv_RoundRectOutline(gCv, x, y, w, h, Ui_S(6), 1, gTheme.border)
    Dim As Long n = repJob.moveN
    Dim As Long mid1 = y + h \ 2
    Cv_FillRect(gCv, x + 2, mid1, w - 4, 1, gTheme.border)
    ' the graph always runs left (start) to right (end) - it is a time axis, like the move list
    Ui_Label(x + Ui_S(6), y + Ui_S(2), w \ 2, Ui_S(18), Tr("rep.graph.white"), FS_SMALL, gTheme.textDim, ALIGN_LEFT)
    Ui_Label(x + Ui_S(6), y + h - Ui_S(20), w \ 2, Ui_S(18), Tr("rep.graph.black"), FS_SMALL, gTheme.textDim, ALIGN_LEFT)
    If n < 1 Then Exit Sub
    Dim As Single px0 = 0, py0 = 0
    For i As Long = 0 To n - 1
        Dim As Long v = repJob.moves(i).whiteAfter
        If v > 1000 Then v = 1000
        If v < -1000 Then v = -1000
        Dim As Single px = x + Ui_S(6) + (w - Ui_S(12)) * (i + 1) / n
        Dim As Single py = mid1 - (h \ 2 - Ui_S(4)) * v / 1000.0
        If i = 0 Then
            px0 = x + Ui_S(6): py0 = mid1
        End If
        Cv_Line(gCv, px0, py0, px, py, Ui_S(2), gTheme.accent)
        px0 = px: py0 = py
    Next
    ' markers (shape + colour) and the selected move
    For i As Long = 0 To n - 1
        Dim As Long v = repJob.moves(i).whiteAfter
        If v > 1000 Then v = 1000
        If v < -1000 Then v = -1000
        Dim As Single px = x + Ui_S(6) + (w - Ui_S(12)) * (i + 1) / n
        Dim As Single py = mid1 - (h \ 2 - Ui_S(4)) * v / 1000.0
        If i = repSel Then Cv_FillRect(gCv, CLng(px), y + 2, 1, h - 4, gTheme.text)
        If repJob.moves(i).verdict >= CLS_MISTAKE Then
            Cv_FillCircle(gCv, px, py, Ui_S(4), VerdictCol(repJob.moves(i).verdict))
            Cv_Ring(gCv, px, py, Ui_S(4), 1, gTheme.text)
        End If
    Next
    If Ui_Hover(x, y, w, h) Then
        gUi.cursor = CURSOR_HAND
        If gIn.mPressed Then
            Dim As Long k = CLng((gIn.mx - x - Ui_S(6)) / ((w - Ui_S(12)) / n) - 0.5)
            If k < 0 Then k = 0
            If k > n - 1 Then k = n - 1
            repSel = k
        End If
    End If
End Sub

Sub Report_Frame()
    If aiAskOpen Then Ui_Block(1)
    If repJob.state = ANA_IDLE AndAlso gEng.state = ENG_READY Then
        Eng_SetOption(gEng, "UCI_LimitStrength", "false")
        Eng_SetOption(gEng, "MultiPV", "1")
        Report_StartAnalysis()
    End If
    If repJob.state = ANA_RUNNING Then
        Ana_Poll(repJob, gEng, repG)
        gUi.anim = 1
        If repJob.state = ANA_DONE Then Report_Record(): Audio_Play(SND_SUCCESS)
    End If
    Dim As Long top = App_TopBar()
    Dim As Long m = Ui_S(16)
    Dim As Long lang = IIf(gSet.lang = LANG_HE, 1, 0)
    ' board: position before the selected move, played move (red) and best move (green)
    ' room for the two-line caption under the board
    Dim As Long bs = gCv.h - top - 2 * m - Ui_S(12) - Ui_S(56)
    If bs > gCv.w * 45 \ 100 Then bs = gCv.w * 45 \ 100
    bs = ((bs - Ui_S(12)) \ 8) * 8
    repBv.x = Ui_MirX(m + Ui_S(6), bs, 0, gCv.w)
    repBv.y = top + m + Ui_S(6)
    repBv.size = bs
    repBv.showCoords = gSet.showCoords
    Bv_ClearMarks(repBv)
    Dim As ChPos shown
    If repSel >= 0 AndAlso repSel < repJob.moveN Then
        Dim As AnaMove Ptr am = @repJob.moves(repSel)
        shown = repG.nodes(repG.nodes(am->node).parent).pos
        Dim As ChMove pm = repG.nodes(am->node).mv
        Bv_AddArrow(repBv, pm.from, pm.dest, IIf(am->verdict >= CLS_INACCURACY, &hC0E0453A, &hA04C8AD9))
        Dim As ChMove bm
        If am->verdict <> CLS_BEST AndAlso Mv_FromUCI(shown, am->bestUci, bm) Then Bv_AddArrow(repBv, bm.from, bm.dest, &hC036A852)
        Bv_SetLastMove(repBv, -1, -1)
    Else
        shown = repG.nodes(Game_MainlineEnd(repG)).pos
    End If
    Dim As ChMove dmy
    Bv_Frame(repBv, shown, dmy, gNow)
    ' selected-move caption under the board
    Dim As Long capY = repBv.y + bs + Ui_S(12)
    If repSel >= 0 AndAlso repSel < repJob.moveN Then
        Dim As AnaMove Ptr am = @repJob.moves(repSel)
        Dim As String cap = TrF("rep.played", "`" & am->moveNo & am->san & VerdictMark(am->verdict) & "`", VerdictName(am->verdict), "`" & Ana_EvalText(am->whiteAfter) & "`")
        If am->verdict <> CLS_BEST AndAlso am->bestSan <> "" Then cap &= "  " & TrF("rep.better", "`" & am->bestLine & "`")
        Ui_TextBlock(Ui_MirX(m + Ui_S(6), bs, 0, gCv.w), capY, bs, cap, FS_SMALL, gTheme.text)
    End If

    ' panel
    Dim As Long pxL = m + Ui_S(6) + bs + Ui_S(26)
    Dim As Long pw = gCv.w - pxL - m
    Dim As Long px = Ui_MirX(pxL, pw, 0, gCv.w), py = top + m
    Dim As Long ph = gCv.h - top - 2 * m
    Ui_Panel(px, py, pw, ph)
    Dim As Long ix = px + Ui_S(16), iw = pw - Ui_S(32)
    Dim As Long y = py + Ui_S(10)
    Ui_Label(ix, y, iw, Ui_S(32), Tr("rep.title"), FS_LARGE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    y += Ui_S(32)
    Ui_Label(ix, y, iw, Ui_S(22), Bidi_Iso(repTitle), FS_SMALL, gTheme.textDim)
    y += Ui_S(26)
    Dim As Long bh = Ui_S(38), bgap = Ui_S(8)
    Dim As Long btnY = py + ph - Ui_S(12) - bh
    Select Case repJob.state
    Case ANA_IDLE, ANA_RUNNING
        Dim As String pt = IIf(gEng.state = ENG_STARTING, Tr("eng.starting"), TrF("rep.progress", Bidi_Iso(CLng(Ana_Progress(repJob) * 100) & "%"), EngMgr_Name()))
        Ui_Label(ix, y, iw, Ui_S(24), pt, FS_BODY, gTheme.text)
        y += Ui_S(28)
        Cv_FillRoundRect(gCv, ix, y, iw, Ui_S(8), Ui_S(4), gTheme.border)
        Dim As Long fw = CLng(iw * Ana_Progress(repJob))
        If fw > 0 Then Cv_FillRoundRect(gCv, Ui_MirX(ix, fw, ix, iw), y, fw, Ui_S(8), Ui_S(4), gTheme.accent)
        y += Ui_S(18)
        Dim As Long cw = Ui_S(200)
        If Ui_Button("rep.cancel", Ui_MirX(ix, cw, ix, iw), y, cw, bh, Tr("rep.cancel"), BTN_NORMAL) Then Ana_Cancel(repJob, gEng)
        y += bh + Ui_S(10)
        Ui_TextBlock(ix, y, iw, Tr("rep.howto"), FS_SMALL, gTheme.textDim)
    Case ANA_FAILED
        Ui_TextBlock(ix, y, iw, TrF("rep.failed", Tr(repJob.errKey)), FS_BODY, gTheme.danger)
    Case Else
        If repJob.state = ANA_CANCELLED Then
            ' partial results are kept
            If repJob.moveN = 0 Then Ana_Finish(repJob, repG)
            Ui_Label(ix, y, iw, Ui_S(24), TrF("rep.partial", Str(repJob.moveN)), FS_SMALL, gTheme.warn)
            y += Ui_S(26)
        End If
        ' everything below scrolls: summary, graph, key moments, phases, recommendations, all moves
        Dim As Long areaY = y, areaH = btnY - Ui_S(10) - y - IIf(gSet.ai.enabled <> 0 AndAlso repSel >= 0, bh + Ui_S(8), 0)
        If areaH < Ui_S(40) Then areaH = Ui_S(40)
        Static As Long contentH
        Dim As Long off = Ui_ScrollBegin("rep.list", px + 2, areaY, pw - 4, areaH, contentH)
        y -= off
        ' summary table (numbers, not colour alone); lines wrap at large text sizes
        Dim As Long colW = (iw - Ui_S(10)) \ 2
        Dim As String cNm(0 To 1), cCnt(0 To 1), cAcpl(0 To 1)
        Dim As Long cardH = 0
        For sd As Long = 0 To 1
            Dim As String nm = Game_GetTag(repG, IIf(sd = 0, "White", "Black"))
            If nm = "" OrElse nm = "?" Then nm = Side_Name(sd)
            cNm(sd) = "**" & Bidi_Iso(nm) & "**" & IIf(sd = repSide, "  (" & Tr("rep.you") & ")", "")
            cCnt(sd) = TrF("rep.counts", Bidi_Iso(Str(Ana_Count(repJob, sd, CLS_INACCURACY))), Bidi_Iso(Str(Ana_Count(repJob, sd, CLS_MISTAKE))), Bidi_Iso(Str(Ana_Count(repJob, sd, CLS_BLUNDER))))
            cAcpl(sd) = TrF("rep.acpl", Bidi_Iso(Str(Ana_ACPL(repJob, sd))))
            Dim As Long hh = Ui_TextHeight(cNm(sd), FS_SMALL, colW - Ui_S(20)) + Ui_TextHeight(cCnt(sd), FS_SMALL, colW - Ui_S(20)) + Ui_TextHeight(cAcpl(sd), FS_SMALL, colW - Ui_S(20)) + Ui_S(16)
            If hh > cardH Then cardH = hh
        Next
        For sd As Long = 0 To 1
            Dim As Long cx = Ui_MirX(ix + sd * (colW + Ui_S(10)), colW, ix, iw)
            Cv_FillRoundRect(gCv, cx, y, colW, cardH, Ui_S(8), gTheme.panelAlt)
            Dim As Long ty = y + Ui_S(6)
            ty += Ui_TextBlock(cx + Ui_S(10), ty, colW - Ui_S(20), cNm(sd), FS_SMALL, gTheme.text)
            ty += Ui_TextBlock(cx + Ui_S(10), ty, colW - Ui_S(20), cCnt(sd), FS_SMALL, gTheme.text)
            Ui_TextBlock(cx + Ui_S(10), ty, colW - Ui_S(20), cAcpl(sd), FS_SMALL, gTheme.textDim)
        Next
        y += cardH + Ui_S(8)
        Report_Graph(ix, y, iw, Ui_S(110))
        y += Ui_S(118)
        Dim As Long yy = y
        Dim As Long crit(Any)
        Dim As Long nc = Ana_CriticalMoments(repJob, crit(), 4)
        Ui_Label(ix, yy, iw, Ui_S(26), Tr("rep.critical"), FS_BODY, gTheme.titleText, ALIGN_START, FACE_BOLD)
        yy += Ui_S(28)
        If nc = 0 Then yy += Ui_TextBlock(ix, yy, iw, Tr("rep.nocritical"), FS_SMALL, gTheme.textDim) + Ui_S(8)
        For k As Long = 0 To nc - 1
            Dim As AnaMove Ptr am = @repJob.moves(crit(k))
            Dim As String t = TrF("rep.moment", "`" & am->moveNo & am->san & VerdictMark(am->verdict) & "`", VerdictName(am->verdict)) & " " & am->comment
            If am->missedTactic Then t &= " " & Tr("rep.missedtactic")
            Dim As Long th = Ui_TextHeight(t, FS_SMALL, iw - Ui_S(20))
            Dim As Long hov = IIf(Ui_Hover(ix, yy, iw, th + Ui_S(10)), 1, 0)
            Cv_FillRoundRect(gCv, ix, yy, iw, th + Ui_S(10), Ui_S(6), IIf(repSel = crit(k), Col_Mix(gTheme.panelAlt, gTheme.accent, 0.15), IIf(hov, gTheme.buttonHover, gTheme.panelAlt)))
            Cv_FillRoundRect(gCv, IIf(gUi.rtl, ix + iw - Ui_S(5), ix), yy, Ui_S(5), th + Ui_S(10), Ui_S(2), VerdictCol(am->verdict))
            Ui_TextBlock(ix + Ui_S(12), yy + Ui_S(5), iw - Ui_S(20), t, FS_SMALL, gTheme.text)
            If hov Then
                gUi.cursor = CURSOR_HAND
                If gIn.mPressed Then repSel = crit(k)
            End If
            yy += th + Ui_S(16)
        Next
        ' phases and recommendations for the learner (or both sides)
        Dim As Long ph0(0 To 2)
        Dim As String catList, recLessons
        For i As Long = 0 To repJob.moveN - 1
            With repJob.moves(i)
                If (repSide < 0 OrElse .mover = repSide) AndAlso .verdict >= CLS_MISTAKE Then
                    ph0(.phase) += 1
                    Dim As Long li = Course_LessonForMistake(.category)
                    If li >= 0 AndAlso InStr(recLessons, "|" & li & "|") = 0 Then recLessons &= "|" & li & "|"
                End If
            End With
        Next
        Dim As String phTxt
        If ph0(0) + ph0(1) + ph0(2) = 0 Then
            phTxt = Tr("rep.phase.none")
        Else
            Dim As Long worst = 0
            For q As Long = 1 To 2
                If ph0(q) > ph0(worst) Then worst = q
            Next
            phTxt = TrF("rep.phase.summary", Bidi_Iso(Str(ph0(0))), Bidi_Iso(Str(ph0(1))), Bidi_Iso(Str(ph0(2)))) & " " & Tr("rep.phase.tip" & worst)
        End If
        Dim As String onm, opl
        If Tut_OpeningFor(Game_MainlineUCI(repG, Game_MainlineEnd(repG)), lang, onm, opl) Then phTxt = TrF("tut.opening", onm) & " " & phTxt
        yy += Ui_S(6)
        Ui_Label(ix, yy, iw, Ui_S(26), Tr("rep.phases"), FS_BODY, gTheme.titleText, ALIGN_START, FACE_BOLD)
        yy += Ui_S(28)
        yy += Ui_TextBlock(ix, yy, iw, phTxt, FS_SMALL, gTheme.text) + Ui_S(10)
        If recLessons <> "" Then
            Ui_Label(ix, yy, iw, Ui_S(26), Tr("rep.recommend"), FS_BODY, gTheme.titleText, ALIGN_START, FACE_BOLD)
            yy += Ui_S(28)
            Dim As String rl = recLessons
            Dim As Long a = 2
            While a < Len(rl)
                Dim As Long b = InStr(a, rl, "|")
                Dim As Long li = ValInt(Mid(rl, a, b - a))
                If Ui_Button("rep.les" & li, ix, yy, iw, Ui_S(34), Course_Lesson(li)->id & "  " & Course_Lesson(li)->title(lang), BTN_NORMAL) Then
                    Lesson_Open(li, 0)
                    App_Go(SCR_LESSON)
                End If
                yy += Ui_S(40)
                a = b + 2
            Wend
        End If
        ' all moves
        yy += Ui_S(6)
        Ui_Label(ix, yy, iw, Ui_S(26), Tr("rep.allmoves"), FS_BODY, gTheme.titleText, ALIGN_START, FACE_BOLD)
        yy += Ui_S(28)
        Dim As Long rowH = Ui_S(24), cx2 = 0
        Dim As Long cellW = Ui_S(118)
        Dim As Long perRow = (iw \ cellW)
        If perRow < 2 Then perRow = 2
        For i As Long = 0 To repJob.moveN - 1
            Dim As Long cxx = ix + (i Mod perRow) * cellW
            Dim As Long cyy = yy + (i \ perRow) * rowH
            Dim As String t = repJob.moves(i).moveNo & repJob.moves(i).san & VerdictMark(repJob.moves(i).verdict)
            Dim As Long hov = IIf(Ui_Hover(cxx, cyy, cellW - 4, rowH - 2), 1, 0)
            If repSel = i OrElse hov Then Cv_FillRoundRect(gCv, cxx, cyy, cellW - 4, rowH - 2, Ui_S(4), IIf(repSel = i, gTheme.accent, gTheme.buttonHover))
            Txt_DrawBox(gCv, cxx + Ui_S(4), cyy, cellW - Ui_S(8), rowH - 2, t, FACE_REGULAR, Ui_FS(FS_SMALL), IIf(repSel = i, gTheme.accentText, IIf(repJob.moves(i).verdict >= CLS_INACCURACY, VerdictCol(repJob.moves(i).verdict), gTheme.text)), ALIGN_LEFT, 0)
            If hov Then
                gUi.cursor = CURSOR_HAND
                If gIn.mPressed Then repSel = i
            End If
            cx2 = i
        Next
        yy += ((repJob.moveN + perRow - 1) \ perRow) * rowH + Ui_S(8)
        yy += Ui_TextBlock(ix, yy, iw, Tr("rep.heuristic"), FS_SMALL, gTheme.textDim) + Ui_S(8)
        contentH = yy + off - areaY
        Ui_ScrollEnd()
    End Select
    ' buttons
    Dim As Long cw = (iw - 3 * bgap) \ 4
    Dim As Long ready = IIf(repJob.state = ANA_DONE OrElse repJob.state = ANA_CANCELLED, 1, 0)
    If Ui_Button("rep.save", Ui_MirX(ix, cw, ix, iw), btnY, cw, bh, Tr("rep.savepgn"), BTN_NORMAL, ready, Tr("tip.repsave")) Then
        Dim As ChGame ann
        Game_CopyFrom(ann, repG)
        Ana_Annotate(repJob, ann)
        Dim As String d = Date, t = Time
        Dim As String fn = Path_Join(Path_Join(App_DataDir(), "exports"), "analysis_" & Mid(d, 7, 4) & Left(d, 2) & Mid(d, 4, 2) & "_" & Left(t, 2) & Mid(t, 4, 2) & Right(t, 2) & ".pgn")
        If Store_WriteAtomic(fn, Pgn_Export(ann)) Then Ui_Toast(TrF("play.saved", fn), TOAST_GOOD) Else Ui_Toast(Tr("err.save"), TOAST_BAD)
    End If
    If Ui_Button("rep.copy", Ui_MirX(ix + cw + bgap, cw, ix, iw), btnY, cw, bh, Tr("play.copypgn"), BTN_NORMAL, ready) Then
        Dim As ChGame ann
        Game_CopyFrom(ann, repG)
        Ana_Annotate(repJob, ann)
        Plat_SetClipboard(Pgn_Export(ann))
        Ui_Toast(Tr("play.copiedpgn"), TOAST_GOOD)
    End If
    If Ui_Button("rep.practise", Ui_MirX(ix + 2 * (cw + bgap), cw, ix, iw), btnY, cw, bh, Tr("rep.practise"), BTN_NORMAL, IIf(repSel >= 0 AndAlso ready <> 0, 1, 0), Tr("tip.reppractise")) Then
        Dim As String fen = Pos_ToFEN(repG.nodes(repG.nodes(repJob.moves(repSel).node).parent).pos)
        Ana_Cancel(repJob, gEng)
        Play_StartNew(PM_ANALYSIS, fen)
        App_Go(SCR_PLAY)
    End If
    If Ui_Button("rep.back", Ui_MirX(ix + 3 * (cw + bgap), cw, ix, iw), btnY, cw, bh, Tr("dlg.back"), BTN_PRIMARY) OrElse Ui_KeyPressed(KEY_ESC) Then
        Ana_Cancel(repJob, gEng)
        App_Go(IIf(repFromScreen = SCR_REPORT, SCR_MENU, repFromScreen))
    End If
    ' the optional AI tutor explains the selected move (engine facts are passed along)
    If gSet.ai.enabled AndAlso ready <> 0 AndAlso repSel >= 0 Then
        Dim As Long aw = Ui_S(280)
        If aw > iw Then aw = iw
        If Ui_Button("rep.askai", Ui_MirX(ix, aw, ix, iw), btnY - bh - Ui_S(8), aw, bh, Tr("ai.ask.button"), BTN_NORMAL, 1, Tr("tip.askai")) Then
            Dim As AnaMove Ptr am = @repJob.moves(repSel)
            Dim As AiContext cx
            Dim As ChPos Ptr pb = @repG.nodes(repG.nodes(am->node).parent).pos
            cx.fen = Pos_ToFEN(*pb)
            cx.sideToMove = pb->side
            cx.learnerSide = repSide
            cx.playedMove = am->moveNo & am->san
            cx.evalText = Ana_EvalText(IIf(am->mover = CLR_WHITE, am->evalBefore, -am->evalBefore))
            cx.bestLine = am->bestLine
            AiAsk_Open(cx)
        End If
    End If
    ' keyboard: previous / next move
    If ready Then
        If Ui_KeyPressed(KEY_RIGHT) AndAlso repSel < repJob.moveN - 1 Then repSel += 1
        If Ui_KeyPressed(KEY_LEFT) AndAlso repSel > 0 Then repSel -= 1
    End If
    Ui_Block(0)
    AiAsk_Frame()
End Sub
