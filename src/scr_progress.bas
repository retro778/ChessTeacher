' scr_progress.bas - progress, statistics, history and backups (included by chessteacher.bas)

Dim Shared As Long progDlg            ' 0 none, 1 confirm restore
Dim Shared As String progBackups()
Dim Shared As Long progBackupN = -1, progRestoreSel = -1

Private Function LangIdx() As Long
    Return IIf(gSet.lang = LANG_HE, 1, 0)
End Function

Private Function LessonIsDone(ByVal li As Long) As Boolean
    Dim As Long st = Prog_Get(Course_Lesson(li)->id)->status
    Return st = LS_DONE OrElse st = LS_TESTEDOUT
End Function

' skill by topic: lessons done / total and the average best score of done lessons
Private Function TopicStats(topics() As String, done() As Long, total() As Long, avg() As Long) As Long
    Dim As Long n = 0
    ReDim topics(0 To 31): ReDim done(0 To 31): ReDim total(0 To 31): ReDim avg(0 To 31)
    Dim As Long sum(0 To 31), sumN(0 To 31)
    For li As Long = 0 To Course_LessonCount() - 1
        Dim As CourseLesson Ptr L = Course_Lesson(li)
        If L->topic = "" OrElse L->isTest Then Continue For
        Dim As Long k = -1
        For j As Long = 0 To n - 1
            If topics(j) = L->topic Then k = j: Exit For
        Next
        If k < 0 AndAlso n < 32 Then k = n: topics(n) = L->topic: n += 1
        If k < 0 Then Continue For
        total(k) += 1
        If LessonIsDone(li) Then
            done(k) += 1
            Dim As LessonProgress Ptr lp = Prog_Get(L->id)
            If lp->status = LS_DONE AndAlso lp->best >= 0 Then sum(k) += lp->best: sumN(k) += 1
        End If
    Next
    For k As Long = 0 To n - 1
        avg(k) = IIf(sumN(k) > 0, sum(k) \ sumN(k), -1)
    Next
    Return n
End Function

' Milestones are computed from the stored data (no separate file, nothing to lose).
Function Prog_Milestones(keys() As String, got() As Long) As Long
    Dim As Long n = 0
    ReDim keys(0 To 23): ReDim got(0 To 23)
    #macro MS(k_, c_)
        keys(n) = k_: got(n) = IIf(c_, 1, 0): n += 1
    #endmacro
    Dim As Long lessonsDone = 0, modA = 1, modB = 1, testsPassed = 0
    For li As Long = 0 To Course_LessonCount() - 1
        Dim As CourseLesson Ptr L = Course_Lesson(li)
        If L->moduleId = "PLACE" Then Continue For
        Dim As Long d = IIf(LessonIsDone(li), 1, 0)
        If L->isTest = 0 Then lessonsDone += d
        If L->isTest AndAlso Prog_Get(L->id)->best >= PASS_SCORE Then testsPassed += 1
        If L->moduleId = "A" AndAlso d = 0 Then modA = 0
        If L->moduleId = "B" AndAlso d = 0 Then modB = 0
    Next
    Dim As Long w, dr, l
    Hist_GameStats(0, w, dr, l)
    Dim As Long bestWin = 0
    For i As Long = 0 To Hist_Count() - 1
        Dim As HistEntry Ptr h = Hist_At(i)
        If h->kind = "game" AndAlso h->result = "win" AndAlso Left(h->detail, 7) = "engine " Then
            If ValInt(Mid(h->detail, 8)) > bestWin Then bestWin = ValInt(Mid(h->detail, 8))
        End If
    Next
    Dim As Long puzzles = Hist_CountKind("puzzles", 0) + Hist_CountKind("missed", 0)
    MS("ms.firstlesson", lessonsDone >= 1)
    MS("ms.fivelessons", lessonsDone >= 5)
    MS("ms.moduleA", modA)
    MS("ms.moduleB", modB)
    MS("ms.test", testsPassed >= 1)
    MS("ms.firstgame", w + dr + l >= 1)
    MS("ms.firstwin", w >= 1)
    MS("ms.winlevel3", bestWin >= 3)
    MS("ms.winlevel5", bestWin >= 5)
    MS("ms.analysis", Hist_CountKind("analysis", 0) >= 1)
    MS("ms.training5", puzzles >= 5)
    MS("ms.days7", Hist_ActiveDays(0) >= 7)
    MS("ms.days30", Hist_ActiveDays(0) >= 30)
    Dim As Long tFin = 0, tWin = 0
    For i As Long = 0 To Hist_Count() - 1
        Dim As HistEntry Ptr h = Hist_At(i)
        If h->kind = "tournament" AndAlso h->result <> "start" Then tFin += 1: If ValInt(h->result) = 1 Then tWin += 1
    Next
    MS("ms.tournament", tFin >= 1)
    MS("ms.tournamentwin", tWin >= 1)
    Return n
End Function

Private Function HistText(ByRef h As HistEntry) As String
    Dim As Long lang = LangIdx()
    Select Case h.kind
    Case "lesson", "review"
        Dim As Long li = Course_FindLesson(IIf(h.kind = "review", h.detail, h.detail))
        Return TrF("hist." & h.kind, IIf(li >= 0, h.detail & " " & Course_Lesson(li)->title(lang), h.detail), Bidi_Iso(h.result & "%"))
    Case "placement": Return TrF("hist.placement", Bidi_Iso(h.extra))
    Case "puzzles", "missed", "endgame": Return TrF("hist." & h.kind, Bidi_Iso(h.result & "%"))
    Case "drill": Return TrF("hist.drill", Tut_OpeningName(ValInt(h.detail), lang), Bidi_Iso(h.result & "%"))
    Case "game"
        ' online games: "online <colour> <opponent>"
        If Left(h.detail, 7) = "online " Then
            Dim As Long sp = InStr(8, h.detail, " ")
            Return TrF("hist.online." & h.result, Bidi_Iso(IIf(sp > 0, Mid(h.detail, sp + 1), "?")))
        End If
        Dim As Long lvl = ValInt(Mid(h.detail, 8))
        Return TrF("hist.game." & h.result, Bidi_Iso(Str(lvl)))
    Case "analysis": Return Tr("hist.analysis")
    Case "famous"
        Dim As Long fi = Famous_Find(h.detail)
        Return TrF("hist.famous", IIf(fi >= 0, Famous_Get(fi)->title(lang), h.detail), Bidi_Iso(h.result & "%"))
    Case "rest": Return Tr("hist.rest")
    Case "tournament"
        If h.result = "start" Then Return TrF("hist.tour.start", Bidi_Iso(h.extra))
        Return TrF("hist.tour.end", Bidi_Iso(h.result), Bidi_Iso(h.extra))
    End Select
    Return ""
End Function

' readable progress report (UTF-8 text) for export
Private Function Prog_ReportText() As String
    Dim As Long lang = LangIdx()
    Dim As String s = Tr("app.title") & " - " & Tr("prog.title") & !"\n" & Date & !"\n\n"
    For mi As Long = 0 To Course_ModuleCount() - 1
        Dim As CourseModule Ptr cm = Course_Module(mi)
        s &= cm->id & "  " & cm->title(lang) & !"\n"
        For k As Long = 0 To cm->lessonCount - 1
            Dim As CourseLesson Ptr L = Course_Lesson(cm->firstLesson + k)
            Dim As LessonProgress Ptr lp = Prog_Get(L->id)
            Dim As String st
            Select Case lp->status
            Case LS_DONE: st = TrF("crs.done", lp->best & "%")
            Case LS_TESTEDOUT: st = Tr("crs.known")
            Case LS_STARTED: st = Tr("crs.started")
            Case Else: st = Tr("crs.new")
            End Select
            s &= "  " & L->id & "  " & L->title(lang) & "  -  " & st & !"\n"
        Next
        s &= !"\n"
    Next
    Dim As Long w, dr, l
    Hist_GameStats(0, w, dr, l)
    s &= TrF("prog.games", Str(w), Str(dr), Str(l)) & !"\n"
    s &= TrF("prog.activedays", Str(Hist_ActiveDays(Prog_Today() - 30))) & !"\n\n"
    Dim As String cats()
    Dim As Long cnt()
    Dim As Long nw = Hist_Weaknesses(cats(), cnt(), Prog_Today() - 60)
    If nw > 0 Then
        s &= Tr("prog.weak") & !"\n"
        For i As Long = 0 To nw - 1
            s &= "  " & Tr("weak." & cats(i)) & ": " & cnt(i) & !"\n"
        Next
    End If
    ' notation marks are for the screen only
    Dim As Long q = InStr(s, "`")
    While q > 0
        s = Left(s, q - 1) & Mid(s, q + 1)
        q = InStr(s, "`")
    Wend
    Return s
End Function

Private Sub Prog_ReloadAll()
    Prog_Load()
    Hist_Load()
    Plan_Load()
    Settings_Load(gSettingsFile)
    App_ApplySettings()
    progBackupN = -1
End Sub

Private Sub Section(ByVal x As Long, ByRef y As Long, ByVal w As Long, ByRef key As String)
    Ui_Label(x, y, w, Ui_S(28), Tr(key), FS_LARGE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    y += Ui_S(32)
End Sub

Sub Progress_Frame()
    Course_EnsureLoaded()
    If progDlg Then Ui_Block(1)
    Dim As Long top = App_TopBar()
    Dim As Long m = Ui_S(18)
    Dim As Long ph = gCv.h - top - 2 * m
    Dim As Long colW = (gCv.w - 3 * m) \ 2
    Dim As Long lang = LangIdx()
    ' ---- start side: summary, skills, weaknesses, milestones
    Dim As Long px = Ui_MirX(m, colW, 0, gCv.w), py = top + m
    Ui_Panel(px, py, colW, ph)
    Dim As Long ix = px + Ui_S(18), iw = colW - Ui_S(36)
    Static As Long hL
    Dim As Long off = Ui_ScrollBegin("prog.left", px + 2, py + 2, colW - 4, ph - 4, hL)
    Dim As Long y = py + Ui_S(12) - off
    Ui_Label(ix, y, iw, Ui_S(40), Tr("prog.title"), FS_TITLE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    y += Ui_S(46)
    Dim As Long lessonsDone = 0, lessonsTotal = 0
    For li As Long = 0 To Course_LessonCount() - 1
        If Course_Lesson(li)->moduleId = "PLACE" OrElse Course_Lesson(li)->isTest Then Continue For
        lessonsTotal += 1
        If LessonIsDone(li) Then lessonsDone += 1
    Next
    Dim As Long w, dr, l
    Hist_GameStats(0, w, dr, l)
    Dim As String sm = TrF("prog.lessons", Bidi_Iso(lessonsDone & "/" & lessonsTotal)) & !"\n" & _
        TrF("prog.games", Bidi_Iso(Str(w)), Bidi_Iso(Str(dr)), Bidi_Iso(Str(l))) & !"\n" & _
        TrF("prog.activedays", Bidi_Iso(Str(Hist_ActiveDays(Prog_Today() - 30)))) & !"\n" & _
        TrF("prog.missedopen", Bidi_Iso(Str(Prog_MissedCount())))
    If gSet.adaptLevel Then sm &= !"\n" & TrF("prog.suggestedlevel", Bidi_Iso(Str(Hist_SuggestedLevel(gSet.oppLevel))))
    Dim As LearnerRating lrt
    If Rating_Compute(lrt) Then
        sm &= !"\n" & TrF(IIf(lrt.games < RATING_PROVISIONAL, "tour.rating.prov", "tour.rating"), Bidi_Iso(Str(lrt.value)), Bidi_Iso(Str(lrt.games)))
    Else
        sm &= !"\n" & TrF("tour.rating.none", Bidi_Iso(Str(RATING_MIN_GAMES)), Bidi_Iso(Str(lrt.games)))
    End If
    y += Ui_TextBlock(ix, y, iw, sm, FS_BODY, gTheme.text) + Ui_S(14)
    ' skills by topic (bar + numbers)
    Section(ix, y, iw, "prog.skills")
    Dim As String tp()
    Dim As Long td(), tt(), ta()
    Dim As Long nt = TopicStats(tp(), td(), tt(), ta())
    Dim As Long labW = iw * 45 \ 100, barW = iw - labW - Ui_S(110)
    For k As Long = 0 To nt - 1
        Ui_Label(Ui_MirX(ix, labW, ix, iw), y, labW, Ui_S(24), Tr("topic." & tp(k)), FS_SMALL, gTheme.text)
        Dim As Long bx = Ui_MirX(ix + labW, barW, ix, iw)
        Cv_FillRoundRect(gCv, bx, y + Ui_S(8), barW, Ui_S(8), Ui_S(4), gTheme.border)
        Dim As Long fw = barW * td(k) \ tt(k)
        ' the bar fills from the reading start (right side in Hebrew)
        If fw > 0 Then Cv_FillRoundRect(gCv, IIf(gUi.rtl, bx + barW - fw, bx), y + Ui_S(8), fw, Ui_S(8), Ui_S(4), gTheme.good)
        Dim As String num = td(k) & "/" & tt(k) & IIf(ta(k) >= 0, "  " & ta(k) & "%", "")
        Ui_Label(Ui_MirX(ix + labW + barW + Ui_S(8), Ui_S(100), ix, iw), y, Ui_S(100), Ui_S(24), Bidi_Iso(num), FS_SMALL, gTheme.textDim, ALIGN_START)
        y += Ui_S(28)
    Next
    y += Ui_S(10)
    ' weaknesses from games and analyses (last 60 days)
    Section(ix, y, iw, "prog.weak")
    Dim As String cats()
    Dim As Long cnt()
    Dim As Long nw = Hist_Weaknesses(cats(), cnt(), Prog_Today() - 60)
    If nw = 0 Then y += Ui_TextBlock(ix, y, iw, Tr("prog.noweak"), FS_SMALL, gTheme.textDim) + Ui_S(10)
    For k As Long = 0 To nw - 1
        If k >= 5 Then Exit For
        Dim As Long li = Course_LessonForMistake(cats(k))
        Dim As Long bw2 = Ui_S(150)
        Ui_Label(Ui_MirX(ix, iw - bw2 - Ui_S(10), ix, iw), y + Ui_S(4), iw - bw2 - Ui_S(10), Ui_S(26), TrF("prog.weakline", Tr("weak." & cats(k)), Bidi_Iso(Str(cnt(k)))), FS_SMALL, gTheme.text)
        If li >= 0 Then
            If Ui_Button("prog.wl" & k, Ui_MirX(ix + iw - bw2, bw2, ix, iw), y, bw2, Ui_S(32), Tr("prog.practise"), BTN_NORMAL, 1, Course_Lesson(li)->title(lang)) Then
                Lesson_Open(li, 0): App_Go(SCR_LESSON)
            End If
        End If
        y += Ui_S(38)
    Next
    y += Ui_S(10)
    ' milestones (symbol + text)
    Section(ix, y, iw, "prog.milestones")
    Dim As String mk()
    Dim As Long mg()
    Dim As Long nm = Prog_Milestones(mk(), mg())
    For k As Long = 0 To nm - 1
        Ui_Label(ix, y, iw, Ui_S(24), IIf(mg(k), Utf8_Encode(&h2714) & "  ", Utf8_Encode(&h25CB) & "  ") & Tr(mk(k)), FS_SMALL, IIf(mg(k), gTheme.good, gTheme.textDim))
        y += Ui_S(26)
    Next
    hL = y + off - py + Ui_S(10)
    Ui_ScrollEnd()

    ' ---- other side: recent activity, backups
    Dim As Long rx = Ui_MirX(2 * m + colW, colW, 0, gCv.w)
    Ui_Panel(rx, py, colW, ph)
    Dim As Long jx = rx + Ui_S(18), jw = colW - Ui_S(36)
    Dim As Long yy = py + Ui_S(12)
    Section(jx, yy, jw, "prog.history")
    Dim As Long bh = Ui_S(38), bgap = Ui_S(10)
    Dim As String bwhere = TrF("prog.backupwhere", Bidi_Iso(Backup_Dir()))
    Dim As Long bwH = Ui_TextHeight(bwhere, FS_SMALL, jw)
    Dim As Long bkH = Ui_S(6) + Ui_S(32) + bwH + Ui_S(10) + bh + Ui_S(8) + Ui_S(26) + bh + Ui_S(18)
    Dim As Long listH = ph - bkH - (yy - py) - Ui_S(10)
    If listH < Ui_S(60) Then listH = Ui_S(60)
    Static As Long hR
    Dim As Long off2 = Ui_ScrollBegin("prog.hist", rx + 2, yy, colW - 4, listH, hR)
    Dim As Long hy = yy - off2, shown = 0
    For i As Long = Hist_Count() - 1 To 0 Step -1
        Dim As HistEntry Ptr h = Hist_At(i)
        Dim As String t = HistText(*h)
        If t = "" Then Continue For
        Dim As String dt = Prog_DayText(h->day)
        Dim As Long dw = Ui_S(110)
        Ui_Label(Ui_MirX(jx, dw, jx, jw), hy, dw, Ui_S(24), Bidi_Iso(dt), FS_SMALL, gTheme.textDim)
        Dim As Long th = Ui_TextBlock(Ui_MirX(jx + dw, jw - dw, jx, jw), hy, jw - dw, t, FS_SMALL, gTheme.text)
        hy += IIf(th > Ui_S(24), th, Ui_S(24)) + Ui_S(4)
        shown += 1
        If shown >= 60 Then Exit For
    Next
    If shown = 0 Then hy += Ui_TextBlock(jx, hy, jw, Tr("prog.nohistory"), FS_SMALL, gTheme.textDim)
    hR = hy + off2 - yy + Ui_S(6)
    Ui_ScrollEnd()
    ' backups
    Dim As Long by = py + ph - bkH
    Cv_FillRect(gCv, jx, by - Ui_S(6), jw, 1, gTheme.border)
    Section(jx, by, jw, "prog.backup")
    If progBackupN < 0 Then progBackupN = Backup_List(progBackups())
    by += Ui_TextBlock(jx, by, jw, bwhere, FS_SMALL, gTheme.textDim) + Ui_S(10)
    Dim As Long cw = (jw - 2 * bgap) \ 3
    If Ui_Button("prog.mkbackup", Ui_MirX(jx, cw, jx, jw), by, cw, bh, Tr("prog.mkbackup"), BTN_PRIMARY, 1, Tr("tip.mkbackup")) Then
        Prog_Save(): Hist_Save(): Plan_Save(): App_SaveSettings()
        Dim As String em
        Dim As String fn = Path_Join(Backup_Dir(), Backup_NewName("backup"))
        Dim As Long n = Backup_Create(fn, em)
        If n >= 0 Then Ui_Toast(TrF("prog.backupdone", Str(n), fn), TOAST_GOOD) Else Ui_Toast(Tr("prog.backupfailed"), TOAST_BAD)
        progBackupN = -1
    End If
    If Ui_Button("prog.export", Ui_MirX(jx + cw + bgap, cw, jx, jw), by, cw, bh, Tr("prog.export"), BTN_NORMAL, 1, Tr("tip.progexport")) Then
        Dim As String d = Date
        Dim As String fn = Path_Join(Path_Join(App_DataDir(), "exports"), "progress_" & Mid(d, 7, 4) & Left(d, 2) & Mid(d, 4, 2) & ".txt")
        If Store_WriteAtomic(fn, Prog_ReportText()) Then Ui_Toast(TrF("play.saved", fn), TOAST_GOOD) Else Ui_Toast(Tr("err.save"), TOAST_BAD)
    End If
    If Ui_Button("prog.restore", Ui_MirX(jx + 2 * (cw + bgap), cw, jx, jw), by, cw, bh, Tr("prog.restore"), BTN_NORMAL, IIf(progBackupN > 0, 1, 0), Tr("tip.restore")) Then
        progRestoreSel = 0: progDlg = 1
    End If
    by += bh + Ui_S(8)
    Ui_Label(jx, by, jw, Ui_S(22), IIf(progBackupN > 0, TrF("prog.lastbackup", Bidi_Iso(progBackups(0))), Tr("prog.nobackup")), FS_SMALL, gTheme.textDim)
    Dim As Long bw3 = Ui_S(160)
    If Ui_Button("prog.back", Ui_MirX(jx + jw - bw3, bw3, jx, jw), py + ph - Ui_S(12) - bh, bw3, bh, Tr("dlg.back"), BTN_NORMAL) OrElse (CBool(progDlg = 0) AndAlso Ui_KeyPressed(KEY_ESC)) Then App_Go(SCR_MENU)
    Ui_Block(0)
    ' restore dialog: choose a backup, then confirm
    If progDlg = 1 Then
        Dim As URect r = Ui_DialogBegin(Ui_S(640), Ui_S(460), Tr("prog.restoretitle"))
        Dim As Long ry = r.y
        ry += Ui_TextBlock(r.x, ry, r.w, Tr("prog.restoretext"), FS_SMALL, gTheme.text) + Ui_S(10)
        For k As Long = 0 To progBackupN - 1
            If k >= 6 Then Exit For
            If Ui_Button("prog.bk" & k, r.x, ry, r.w, Ui_S(34), Bidi_Iso(progBackups(k)), IIf(k = progRestoreSel, BTN_SELECTED, BTN_NORMAL)) Then progRestoreSel = k
            ry += Ui_S(40)
        Next
        Dim As Long bw = (r.w - Ui_S(12)) \ 2
        If Ui_Button("prog.dorestore", Ui_MirX(r.x, bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("prog.dorestore"), BTN_DANGER) Then
            Dim As String em
            Dim As Long n = Backup_Restore(Path_Join(Backup_Dir(), progBackups(progRestoreSel)), em)
            If n >= 0 Then
                Prog_ReloadAll()
                Ui_Toast(TrF("prog.restored", Str(n)), TOAST_GOOD)
            Else
                Log_Msg("restore failed: " & em)
                Ui_Toast(Tr("prog.restorefailed"), TOAST_BAD)
            End If
            progDlg = 0
        End If
        If Ui_Button("dlg.cancel", Ui_MirX(r.x + bw + Ui_S(12), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("dlg.cancel")) OrElse Ui_KeyPressed(KEY_ESC) Then progDlg = 0
    End If
End Sub
