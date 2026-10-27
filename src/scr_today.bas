' scr_today.bas - the daily study plan (included by chessteacher.bas)


Dim Shared As Long todayMinIdx = -1, todayNewDlg

Private Function MinutesIdx(ByVal m As Long) As Long
    Select Case m
    Case Is <= 10: Return 0
    Case Is <= 20: Return 1
    Case Is <= 30: Return 2
    End Select
    Return 3
End Function

Sub Today_Ensure()
    Course_EnsureLoaded()
    If Not Plan_IsCurrent() Then
        Plan_Build(gSet.studyMinutes)
        Plan_Save()
    End If
End Sub

Private Function ItemTitle(ByRef it As PlanItem) As String
    Dim As Long lang = IIf(gSet.lang = LANG_HE, 1, 0)
    Select Case it.kind
    Case PI_MISSED: Return TrF("plan.t.missed", Bidi_Iso(Str(it.count)))
    Case PI_REVIEW
        Dim As Long li = Course_FindLesson(it.lessonId)
        Return TrF("plan.t.review", IIf(li >= 0, Course_Lesson(li)->title(lang), it.lessonId))
    Case PI_PUZZLES: Return TrF("plan.t.puzzles", Bidi_Iso(Str(it.count)))
    Case PI_LESSON
        Dim As Long li = Course_FindLesson(it.lessonId)
        Return TrF("plan.t.lesson", it.lessonId & " " & IIf(li >= 0, Course_Lesson(li)->title(lang), ""))
    Case PI_DRILL: Return TrF("plan.t.drill", Tut_OpeningName(it.opening, lang))
    Case PI_GAME: Return TrF("plan.t.game", Bidi_Iso(Str(IIf(gSet.adaptLevel, Hist_SuggestedLevel(gSet.oppLevel), gSet.oppLevel))))
    Case PI_ANALYSE: Return Tr("plan.t.analyse")
    Case PI_ENDGAME
        Dim As Long li = Course_FindLesson(it.stepLes(0))
        Return TrF("plan.t.endgame", IIf(li >= 0, Course_Lesson(li)->title(lang), it.stepLes(0)))
    End Select
    Return ""
End Function

Private Function ItemWhy(ByRef it As PlanItem) As String
    Select Case it.kind
    Case PI_MISSED: Return Tr("plan.w.missed")
    Case PI_REVIEW: Return Tr("plan.w.review")
    Case PI_PUZZLES
        If it.extra <> "" Then Return TrF("plan.w.puzzlesfocus", Tr("weak." & it.extra))
        Return Tr("plan.w.puzzles")
    Case PI_LESSON: Return Tr("plan.w.lesson")
    Case PI_DRILL: Return Tr("plan.w.drill")
    Case PI_GAME: Return Tr("plan.w.game")
    Case PI_ANALYSE: Return Tr("plan.w.analyse")
    Case PI_ENDGAME: Return Tr("plan.w.endgame")
    End Select
    Return ""
End Function

Private Sub Today_Start(ByVal k As Long)
    Dim As PlanItem Ptr it = @gPlan.items(k)
    Select Case it->kind
    Case PI_MISSED, PI_REVIEW, PI_PUZZLES, PI_DRILL, PI_ENDGAME
        If Drill_Open(k) Then App_Go(SCR_LESSON) Else Ui_Toast(Tr("plan.nothing"), TOAST_BAD): it->done = 1: Plan_Save()
    Case PI_LESSON
        Dim As Long li = Course_FindLesson(it->lessonId)
        If li >= 0 Then
            Dim As LessonProgress Ptr lp = Prog_Get(it->lessonId)
            Lesson_Open(li, IIf(lp->status = LS_STARTED, lp->stepAt, 0))
            App_Go(SCR_LESSON)
        End If
    Case PI_GAME
        ' the usual new-game dialog, preset for a training game
        NewGame_Open(PM_ENGINE)
        todayNewDlg = 1
    Case PI_ANALYSE
        Dim As ChGame tg
        Dim As String c
        If File_ReadAll(Path_Join(Path_Join(App_DataDir(), "games"), it->extra), c) Then
            Dim As String em
            If Pgn_ParseOne(c, tg, em) Then
                Dim As Long side = -1
                If Game_GetTag(tg, "CTPlayerSide") <> "" Then side = ValInt(Game_GetTag(tg, "CTPlayerSide"))
                Report_Open(tg, side, it->extra)
                App_Go(SCR_REPORT)
                Exit Sub
            End If
        End If
        Ui_Toast(Tr("plan.gamemissing"), TOAST_BAD)
        it->done = 1
        Plan_Save()
    End Select
End Sub

Sub Today_Frame()
    Today_Ensure()
    If todayNewDlg Then Ui_Block(1)
    Dim As Long top = App_TopBar()
    Dim As Long m = Ui_S(18)
    Dim As Long pw = Ui_S(900)
    If pw > gCv.w - 2 * m Then pw = gCv.w - 2 * m
    Dim As Long px = (gCv.w - pw) \ 2, py = top + m
    Dim As Long ph = gCv.h - top - 2 * m
    Ui_Panel(px, py, pw, ph)
    Dim As Long ix = px + Ui_S(20), iw = pw - Ui_S(40)
    Dim As Long y = py + Ui_S(12)
    Ui_Label(ix, y, iw, Ui_S(40), Tr("plan.title"), FS_TITLE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    y += Ui_S(44)
    ' a friendly note after a break (no streak pressure, no penalties)
    Dim As Long lastActive = -1
    For i As Long = Hist_Count() - 1 To 0 Step -1
        Dim As HistEntry Ptr h = Hist_At(i)
        If h->kind <> "rest" AndAlso h->kind <> "mistake" AndAlso h->day < Prog_Today() Then lastActive = h->day: Exit For
    Next
    Dim As String intro = Tr("plan.intro")
    If lastActive >= 0 AndAlso Prog_Today() - lastActive >= 3 Then intro = Tr("plan.welcomeback") & " " & intro
    y += Ui_TextBlock(ix, y, iw, intro, FS_BODY, gTheme.textDim) + Ui_S(10)
    ' session length
    If todayMinIdx < 0 Then todayMinIdx = MinutesIdx(gSet.studyMinutes)
    Dim As Long prevIdx = todayMinIdx
    Ui_Choice("plan.minutes", ix, y, iw, Ui_S(40), Tr("plan.minutes"), TrF("plan.min", "10") & "|" & TrF("plan.min", "20") & "|" & TrF("plan.min", "30") & "|" & TrF("plan.min", "60"), todayMinIdx, Tr("tip.planminutes"))
    If todayMinIdx <> prevIdx Then
        Dim As Long mins(0 To 3) = {10, 20, 30, 60}
        gSet.studyMinutes = mins(todayMinIdx)
        App_SaveSettings()
        ' rebuild, keeping what was already done today
        Dim As DayPlan old1 = gPlan
        Plan_Build(gSet.studyMinutes)
        For k As Long = 0 To gPlan.n - 1
            For j As Long = 0 To old1.n - 1
                If old1.items(j).done AndAlso old1.items(j).kind = gPlan.items(k).kind AndAlso old1.items(j).lessonId = gPlan.items(k).lessonId Then gPlan.items(k).done = 1
            Next
        Next
        Plan_Save()
    End If
    y += Ui_S(50)
    Dim As Long bh = Ui_S(40), bgap = Ui_S(10)
    Dim As Long btnY = py + ph - Ui_S(14) - bh
    If gPlan.restDay OrElse gPlan.postponed Then
        y += Ui_S(20)
        Ui_TextBlock(ix, y, iw, Tr(IIf(gPlan.restDay, "plan.resting", "plan.postponed")), FS_LARGE, gTheme.text)
        Dim As Long cw = Ui_S(280)
        If Ui_Button("plan.resume", Ui_MirX(ix, cw, ix, iw), btnY, cw, bh, Tr("plan.resumetoday"), BTN_PRIMARY) Then
            gPlan.restDay = 0: gPlan.postponed = 0: Plan_Save()
        End If
    Else
        ' items
        Dim As Long done = Plan_DoneCount(), totalMin = 0, firstOpen = -1
        For k As Long = 0 To gPlan.n - 1
            totalMin += gPlan.items(k).minutes
            If firstOpen < 0 AndAlso gPlan.items(k).done = 0 Then firstOpen = k
        Next
        Ui_Label(ix, y, iw, Ui_S(24), TrF("plan.status", Bidi_Iso(done & "/" & gPlan.n), Bidi_Iso(Str(totalMin))), FS_SMALL, gTheme.textDim)
        y += Ui_S(28)
        Dim As Long areaY = y, areaH = btnY - Ui_S(10) - y
        Static As Long contentH
        Dim As Long off = Ui_ScrollBegin("plan.list", px + 2, areaY, pw - 4, areaH, contentH)
        Dim As Long yy = areaY - off
        For k As Long = 0 To gPlan.n - 1
            Dim As PlanItem Ptr it = @gPlan.items(k)
            Dim As String why = ItemWhy(*it)
            Dim As Long tw = iw - Ui_S(200)
            Dim As Long wh = Ui_TextHeight(why, FS_SMALL, tw)
            Dim As Long rowH = Ui_S(38) + wh + Ui_S(12)
            If rowH < Ui_S(76) Then rowH = Ui_S(76)
            Cv_FillRoundRect(gCv, ix, yy, iw, rowH - Ui_S(8), Ui_S(8), IIf(k = firstOpen, Col_Mix(gTheme.panelAlt, gTheme.accent, 0.10), gTheme.panelAlt))
            ' status mark with text: done items keep their place
            Dim As String mark = IIf(it->done, Utf8_Encode(&h2714) & " ", (k + 1) & ". ")
            Dim As Long tx = Ui_MirX(ix + Ui_S(14), tw, ix, iw)
            Ui_Label(tx, yy + Ui_S(6), tw, Ui_S(28), mark & ItemTitle(*it), FS_BODY, IIf(it->done, gTheme.good, gTheme.text), ALIGN_START, FACE_BOLD)
            Ui_TextBlock(tx, yy + Ui_S(36), tw, why, FS_SMALL, gTheme.textDim)
            Dim As Long bw2 = Ui_S(160)
            Dim As Long bxx = Ui_MirX(ix + iw - bw2 - Ui_S(14), bw2, ix, iw)
            Ui_Label(bxx, yy + Ui_S(4), bw2, Ui_S(24), TrF("plan.min", Bidi_Iso(Str(it->minutes))), FS_SMALL, gTheme.textDim, ALIGN_CENTER)
            If Ui_Button("plan.go" & k, bxx, yy + Ui_S(30), bw2, Ui_S(36), IIf(it->done, Tr("plan.again"), Tr("plan.start")), IIf(k = firstOpen, BTN_PRIMARY, BTN_NORMAL)) Then Today_Start(k)
            yy += rowH
        Next
        If done = gPlan.n AndAlso gPlan.n > 0 Then
            yy += Ui_S(6)
            yy += Ui_TextBlock(ix, yy, iw, Utf8_Encode(&h2714) & " " & Tr("plan.alldone"), FS_LARGE, gTheme.good) + Ui_S(10)
        End If
        contentH = yy + off - areaY
        Ui_ScrollEnd()
        ' bottom buttons: rest day, postpone, back
        Dim As Long cw = (iw - 2 * bgap) \ 3
        If Ui_Button("plan.rest", Ui_MirX(ix, cw, ix, iw), btnY, cw, bh, Tr("plan.restday"), BTN_NORMAL, 1, Tr("tip.planrest")) Then
            gPlan.restDay = 1: Plan_Save()
            Hist_Add("rest", "", ""): Hist_Save()
        End If
        If Ui_Button("plan.later", Ui_MirX(ix + cw + bgap, cw, ix, iw), btnY, cw, bh, Tr("plan.postpone"), BTN_NORMAL, 1, Tr("tip.planpostpone")) Then
            gPlan.postponed = 1: Plan_Save()
        End If
    End If
    Dim As Long cw3 = (iw - 2 * bgap) \ 3
    If Ui_Button("plan.back", Ui_MirX(ix + 2 * (cw3 + bgap), cw3, ix, iw), btnY, cw3, bh, Tr("dlg.back"), BTN_NORMAL) OrElse (CBool(todayNewDlg = 0) AndAlso Ui_KeyPressed(KEY_ESC)) Then App_Go(SCR_MENU)
    Ui_Block(0)
    If todayNewDlg Then
        Dim As Long r = NewGame_Dialog()
        If r = 1 Then App_Go(SCR_PLAY)
        If r <> 0 Then todayNewDlg = 0
    End If
End Sub
