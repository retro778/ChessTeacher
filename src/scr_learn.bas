' scr_learn.bas - course map and lesson player (included by chessteacher.bas)

Dim Shared As Long crsLoaded, crsSel
Dim Shared As String crsLoadErr

' ---- lesson player state ----
Type LessonRun
    lesson As Long
    stepNo As Long
    p As ChPos               ' position on the board now
    startPos As ChPos
    hasBoard As Long
    solved As Long           ' current step finished (correct, solution shown, or skipped)
    attempts As Long
    hintLevel As Long
    shownSolution As Long
    feedback As String
    fbKind As Long           ' 0 none, 1 good, 2 bad, 3 info
    found As String          ' squares found (square steps)
    wrongSq As Long
    choiceWrong As String    ' "|2|3|" wrongly chosen options
    lineIdx As Long
    replyAt As Double
    revertAt As Double
    points(0 To 199) As Single
    gradedN As Long
    finished As Long
    score As Long
    summary As String
    bv As BoardView
    ' daily-plan drill: a list of exercises taken from several lessons (or one built step)
    drill As Long            ' PI_* kind, 0 = a normal lesson
    drillN As Long
    drillIdx As Long
    drillLes(0 To 15) As Long
    drillStep(0 To 15) As Long
    planIdx As Long
    custom As Long           ' 1 = the step is lr.cstep (opening drill)
    cstep As CourseStep
    drillTitle As String
    ' play-out steps against the engine
    playSide As Long
    playMoves As Long        ' moves made by the learner
    playThinking As Long     ' 0 idle, 1 engine reply, 2 hint for the learner
    playPending As Long      ' a search waits for the engine to be ready
    playOver As Long         ' the attempt failed: restart or skip
    playHint As String       ' suggested move (UCI) shown as an arrow
End Type
Dim Shared As LessonRun lr


Function Course_EnsureLoaded() As Boolean
    If crsLoaded Then Return crsLoadErr = ""
    crsLoaded = 1
    Dim As String em
    If Not Course_Load(Path_Join(Path_Join(App_ResDir(), "data"), "course"), em) Then
        crsLoadErr = em
        Log_Msg("course load: " & em)
        Return Course_LessonCount() > 0
    End If
    Return True
End Function

Private Function LangI() As Long
    Return IIf(gSet.lang = LANG_HE, 1, 0)
End Function

Private Function LessonDone(ByVal li As Long) As Boolean
    Dim As LessonProgress Ptr lp = Prog_Get(Course_Lesson(li)->id)
    Return lp->status = LS_DONE OrElse lp->status = LS_TESTEDOUT
End Function

' first lesson (in course order) that is not done; tests and placement excluded
Function Course_NextRecommended() As Long
    For li As Long = 0 To Course_LessonCount() - 1
        Dim As CourseLesson Ptr L = Course_Lesson(li)
        If L->moduleId = "PLACE" Then Continue For
        If Not LessonDone(li) Then Return li
    Next
    Return -1
End Function

' prerequisites that are not yet done, as "A2, A3"
Private Function MissingReqs(ByVal li As Long) As String
    Dim As String r = Trim(Course_Lesson(li)->requires) & " ", out1
    Dim As Long a = 1
    While a <= Len(r)
        Dim As Long b = InStr(a, r, " ")
        Dim As String w = Mid(r, a, b - a)
        If w <> "" Then
            Dim As Long k = Course_FindLesson(w)
            If k >= 0 AndAlso Not LessonDone(k) Then out1 &= IIf(out1 = "", "", ", ") & Course_Lesson(k)->title(LangI())
        End If
        a = b + 1
    Wend
    Return out1
End Function

' ---------------- course map ----------------

Sub Course_Frame()
    Dim As Long top = App_TopBar()
    Dim As Long m = Ui_S(18)
    If Not Course_EnsureLoaded() Then
        Ui_Panel(m, top + m, gCv.w - 2 * m, Ui_S(120))
        Ui_TextBlock(m + Ui_S(20), top + m + Ui_S(20), gCv.w - 2 * m - Ui_S(40), Tr("crs.loaderror"), FS_BODY, gTheme.danger)
        Exit Sub
    End If
    Dim As Long li0 = 0
    ' left: modules
    Dim As Long colW = Ui_S(380)
    If colW > gCv.w * 38 \ 100 Then colW = gCv.w * 38 \ 100
    Dim As Long ph = gCv.h - top - 2 * m
    Dim As Long px = Ui_MirX(m, colW, 0, gCv.w), py = top + m
    Ui_Panel(px, py, colW, ph)
    Dim As Long ix = px + Ui_S(16), iw = colW - Ui_S(32)
    Dim As Long y = py + Ui_S(12)
    Ui_Label(ix, y, iw, Ui_S(36), Tr("crs.title"), FS_TITLE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    y += Ui_S(44)
    Dim As Long rec = Course_NextRecommended()
    If rec >= 0 Then
        Dim As String rt = TrF("crs.continue", Course_Lesson(rec)->title(LangI()))
        If Ui_Button("crs.next", ix, y, iw, Ui_S(44), rt, BTN_PRIMARY, 1, Tr("tip.crsnext")) Then Lesson_Open(rec, Prog_Get(Course_Lesson(rec)->id)->stepAt): App_Go(SCR_LESSON): Exit Sub
        y += Ui_S(54)
    End If
    Dim As Long placeMod = -1
    ' the module list scrolls (8 modules, placement test and famous games)
    Dim As Long goLesson = -1, goFamous = 0
    Dim As Long mlTop = y, mlH = py + ph - Ui_S(12) - y
    Static As Long mlContent
    Dim As Long mlOff = Ui_ScrollBegin("crs.modules", px + 2, mlTop, colW - 4, mlH, mlContent)
    y -= mlOff
    For mi As Long = 0 To Course_ModuleCount() - 1
        Dim As CourseModule Ptr cm = Course_Module(mi)
        If cm->id = "PLACE" Then placeMod = mi: Continue For
        Dim As Long done = 0
        For k As Long = 0 To cm->lessonCount - 1
            If LessonDone(cm->firstLesson + k) Then done += 1
        Next
        Dim As Long cardH = Ui_S(74)
        Dim As Long sel = IIf(crsSel = mi, 1, 0)
        Dim As Long hov = IIf(Ui_Hover(ix, y, iw, cardH), 1, 0)
        Cv_FillRoundRect(gCv, ix, y, iw, cardH, Ui_S(8), IIf(sel, Col_Mix(gTheme.panelAlt, gTheme.accent, 0.15), IIf(hov, gTheme.buttonHover, gTheme.panelAlt)))
        If sel Then Cv_RoundRectOutline(gCv, ix, y, iw, cardH, Ui_S(8), 2, gTheme.accent)
        Ui_Label(ix + Ui_S(12), y + Ui_S(6), iw - Ui_S(24), Ui_S(28), cm->id & "  " & Utf8_Encode(&h00B7) & "  " & cm->title(LangI()), FS_LARGE, gTheme.text, ALIGN_START, FACE_BOLD)
        Ui_Label(ix + Ui_S(12), y + Ui_S(36), iw - Ui_S(24), Ui_S(22), TrF("crs.moduleprogress", Bidi_Iso(done & "/" & cm->lessonCount)), FS_SMALL, gTheme.textDim)
        ' progress bar (with the numbers above, not colour alone)
        Dim As Long bw = iw - Ui_S(24)
        Cv_FillRoundRect(gCv, ix + Ui_S(12), y + cardH - Ui_S(12), bw, Ui_S(6), Ui_S(3), gTheme.border)
        If cm->lessonCount > 0 AndAlso done > 0 Then
            Dim As Long fw = bw * done \ cm->lessonCount
            Cv_FillRoundRect(gCv, Ui_MirX(ix + Ui_S(12), fw, ix + Ui_S(12), bw), y + cardH - Ui_S(12), fw, Ui_S(6), Ui_S(3), gTheme.good)
        End If
        If hov Then
            gUi.cursor = CURSOR_HAND
            If gIn.mPressed Then crsSel = mi: Ui_ScrollTo("crs.lessons", 0)
        End If
        y += cardH + Ui_S(10)
    Next
    ' placement test
    If placeMod >= 0 Then
        Dim As CourseModule Ptr pm = Course_Module(placeMod)
        y += Ui_S(6)
        y += Ui_TextBlock(ix, y, iw, pm->desc(LangI()), FS_SMALL, gTheme.textDim) + Ui_S(6)
        If Ui_Button("crs.place", ix, y, iw, Ui_S(40), Tr("crs.placement"), BTN_NORMAL, 1, Tr("tip.placement")) Then
            goLesson = pm->firstLesson
        End If
        y += Ui_S(50)
    End If
    ' famous games with commentary
    If Ui_Button("crs.famous", ix, y, iw, Ui_S(40), Utf8_Encode(&h265B) & "  " & Tr("fam.title"), BTN_NORMAL, 1, Tr("tip.famous")) Then goFamous = 1
    y += Ui_S(50)
    mlContent = y + mlOff - mlTop
    Ui_ScrollEnd()
    If goLesson >= 0 Then Lesson_Open(goLesson, 0): App_Go(SCR_LESSON): Exit Sub
    If goFamous Then App_Go(SCR_GAMES): Exit Sub

    ' right: lessons of the selected module
    If crsSel < 0 OrElse crsSel >= Course_ModuleCount() OrElse crsSel = placeMod Then crsSel = 0
    Dim As CourseModule Ptr cm = Course_Module(crsSel)
    Dim As Long rxL = m * 2 + colW, rw = gCv.w - rxL - m
    Dim As Long rx = Ui_MirX(rxL, rw, 0, gCv.w)
    Ui_Panel(rx, py, rw, ph)
    Dim As Long jx = rx + Ui_S(18), jw = rw - Ui_S(36)
    Dim As Long yy = py + Ui_S(12)
    Ui_Label(jx, yy, jw, Ui_S(36), cm->title(LangI()), FS_TITLE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    yy += Ui_S(40)
    yy += Ui_TextBlock(jx, yy, jw, cm->desc(LangI()), FS_BODY, gTheme.textDim) + Ui_S(10)
    Dim As Long listY = yy, listH = py + ph - Ui_S(12) - yy
    Static As Long contentH
    Dim As Long off = Ui_ScrollBegin("crs.lessons", rx + 2, listY, rw - 4, listH, contentH)
    Dim As Long ly = listY - off
    Dim As Long today = Prog_Today()
    For k As Long = 0 To cm->lessonCount - 1
        Dim As Long li = cm->firstLesson + k
        Dim As CourseLesson Ptr L = Course_Lesson(li)
        Dim As LessonProgress Ptr lp = Prog_Get(L->id)
        Dim As String miss = MissingReqs(li)
        Dim As String status
        Dim As ULong stCol = gTheme.textDim
        Select Case lp->status
        Case LS_DONE
            status = Utf8_Encode(&h2714) & " " & TrF("crs.done", Bidi_Iso(lp->best & "%"))
            stCol = gTheme.good
            If lp->dueDay > 0 AndAlso lp->dueDay <= today Then status &= "  " & Utf8_Encode(&h21BB) & " " & Tr("crs.reviewdue"): stCol = gTheme.warn
        Case LS_TESTEDOUT
            status = Utf8_Encode(&h2714) & " " & Tr("crs.known"): stCol = gTheme.good
        Case LS_STARTED
            status = Utf8_Encode(&h25D0) & " " & IIf(lp->last >= 0, TrF("crs.lastscore", Bidi_Iso(lp->last & "%")), Tr("crs.started"))
            stCol = gTheme.accent
        Case Else
            status = IIf(li = rec, Utf8_Encode(&h2192) & " " & Tr("crs.recommended"), Tr("crs.new"))
            If li = rec Then stCol = gTheme.accent
        End Select
        Dim As String obj = IIf(L->isTest, Tr("crs.testdesc"), L->objective(LangI()))
        Dim As Long oh = Ui_TextHeight(obj, FS_SMALL, jw - Ui_S(200))
        Dim As Long rowH = Ui_S(34) + oh + IIf(miss <> "", Ui_S(22), 0) + Ui_S(14)
        ' room for the status line and the button on the other side
        If rowH < Ui_S(84) Then rowH = Ui_S(84)
        Cv_FillRoundRect(gCv, jx, ly, jw, rowH - Ui_S(6), Ui_S(8), IIf(li = rec, Col_Mix(gTheme.panelAlt, gTheme.accent, 0.08), gTheme.panelAlt))
        Dim As Long tx = jx + Ui_S(12), tw = jw - Ui_S(200)
        Ui_Label(Ui_MirX(tx, tw, jx, jw), ly + Ui_S(4), tw, Ui_S(28), L->id & "  " & L->title(LangI()), FS_BODY, gTheme.text, ALIGN_START, FACE_BOLD)
        Ui_TextBlock(Ui_MirX(tx, tw, jx, jw), ly + Ui_S(32), tw, obj, FS_SMALL, gTheme.textDim)
        If miss <> "" Then Ui_Label(Ui_MirX(tx, tw, jx, jw), ly + Ui_S(34) + oh, tw, Ui_S(22), TrF("crs.requires", miss), FS_SMALL, gTheme.warn)
        Dim As Long bw2 = Ui_S(160)
        Dim As Long bxx = Ui_MirX(jx + jw - bw2 - Ui_S(12), bw2, jx, jw)
        Ui_Label(bxx, ly + Ui_S(4), bw2, Ui_S(26), status, FS_SMALL, stCol, ALIGN_CENTER)
        Dim As String blab = IIf(lp->status = LS_STARTED AndAlso lp->stepAt > 0, Tr("crs.resume"), IIf(lp->status = LS_DONE OrElse lp->status = LS_TESTEDOUT, Tr("crs.repeat"), Tr("crs.start")))
        If Ui_Button("crs.l" & li, bxx, ly + Ui_S(32), bw2, Ui_S(36), blab, IIf(li = rec, BTN_PRIMARY, BTN_NORMAL)) Then
            Lesson_Open(li, IIf(lp->status = LS_STARTED, lp->stepAt, 0))
            App_Go(SCR_LESSON)
        End If
        ly += rowH
    Next
    contentH = ly + off - listY + Ui_S(10)
    Ui_ScrollEnd()
    If Ui_KeyPressed(KEY_ESC) Then App_Go(SCR_MENU)
End Sub

' ---------------- lesson player ----------------

' number of moves in a step's line
Private Function Course_LineLen(ByRef st As CourseStep) As Long
    Dim As String lm = Trim(st.lineMoves) & " "
    Dim As Long a = 1, n = 0
    While a <= Len(lm)
        Dim As Long b = InStr(a, lm, " ")
        If b > a Then n += 1
        a = b + 1
    Wend
    Return n
End Function

Private Function CurStep() As CourseStep Ptr
    If lr.custom Then Return @lr.cstep
    Return Course_Step(lr.lesson, lr.stepNo)
End Function

' index into lr.points: the step in a lesson, the item in a drill
Private Function PtIdx() As Long
    Return IIf(lr.drill <> 0, lr.drillIdx, lr.stepNo)
End Function

Private Sub Step_Setup()
    Dim As CourseStep Ptr st = CurStep()
    lr.solved = 0: lr.attempts = 0: lr.hintLevel = 0: lr.shownSolution = 0
    lr.feedback = "": lr.fbKind = 0: lr.found = "": lr.wrongSq = -1
    lr.choiceWrong = "": lr.lineIdx = 0: lr.replyAt = 0: lr.revertAt = 0
    Bv_Init(lr.bv)
    lr.hasBoard = IIf(Course_StepPos(*st, lr.p), 1, 0)
    lr.startPos = lr.p
    lr.bv.flipped = st->flip
    ' Black to move in a move exercise: show the board from Black's side
    If st->kind = STEP_MOVE AndAlso lr.hasBoard AndAlso lr.p.side = CLR_BLACK AndAlso st->flip = 0 Then lr.bv.flipped = 1
    lr.bv.labelSquares = st->labels
    If st->kind = STEP_TEXT Then lr.solved = 1
    lr.playThinking = 0: lr.playPending = 0: lr.playOver = 0: lr.playMoves = 0: lr.playHint = ""
    If Eng_IsThinking(gEng) Then Eng_Stop(gEng)
    If st->kind = STEP_PLAY AndAlso lr.hasBoard Then
        lr.playSide = lr.p.side
        lr.bv.flipped = IIf(lr.playSide = CLR_BLACK, 1, 0)
        ' the engine is shared: the play screen and the tutor configure it again when needed
        gPlay.engPhase = 0: gPlay.engSearching = 0: gPlay.anaConfigured = 0: gPlay.anaSearching = 0
        gPlay.tutPhase = TP_IDLE
        EngMgr_Ensure()
    End If
    If lr.drill = 0 Then Prog_LessonStarted(Course_Lesson(lr.lesson)->id, lr.stepNo)
End Sub

Sub Lesson_Open(ByVal li As Long, ByVal fromStep As Long)
    lr.drill = 0: lr.custom = 0: lr.drillN = 0
    lr.lesson = li
    If fromStep < 0 OrElse fromStep >= Course_Lesson(li)->stepCount Then fromStep = 0
    lr.stepNo = fromStep
    For i As Long = 0 To 199: lr.points(i) = -1: Next
    lr.finished = 0
    lr.summary = ""
    Step_Setup()
End Sub

Private Function ColorOf(ByRef code As String) As ULong
    Select Case code
    Case "r": Return &h90E0453A
    Case "b": Return &h904C8AD9
    Case "y": Return &h90E3C02B
    End Select
    Return &h9036A852
End Function

Private Sub ApplyMarks(ByRef st As CourseStep)
    Bv_ClearMarks(lr.bv)
    Dim As String s = Trim(st.marks) & " "
    Dim As Long a = 1
    While a <= Len(s)
        Dim As Long b = InStr(a, s, " ")
        Dim As String w = Mid(s, a, b - a)
        If w <> "" Then
            Dim As Long cp = InStr(w, ":")
            Bv_AddMark(lr.bv, Sq_Parse(IIf(cp > 0, Left(w, cp - 1), w)), ColorOf(IIf(cp > 0, Mid(w, cp + 1), "g")), 0)
        End If
        a = b + 1
    Wend
    s = Trim(st.arrows) & " "
    a = 1
    While a <= Len(s)
        Dim As Long b = InStr(a, s, " ")
        Dim As String w = Mid(s, a, b - a)
        If Len(w) >= 4 Then
            Dim As Long cp = InStr(w, ":")
            Bv_AddArrow(lr.bv, Sq_Parse(Left(w, 2)), Sq_Parse(Mid(w, 3, 2)), ColorOf(IIf(cp > 0, Mid(w, cp + 1), "g")) Or &hB0000000)
        End If
        a = b + 1
    Wend
    ' found squares in a square exercise
    s = lr.found
    a = 1
    While a + 1 <= Len(s)
        Bv_AddMark(lr.bv, Sq_Parse(Mid(s, a, 2)), &h9036A852, 0)
        a += 3
    Wend
    If lr.wrongSq >= 0 Then Bv_AddMark(lr.bv, lr.wrongSq, &h90E0453A, 0)
End Sub

' points for the step just solved
Private Sub Step_Score(ByVal correct As Long)
    Dim As CourseStep Ptr st = CurStep()
    If st->graded = 0 OrElse lr.points(PtIdx()) >= 0 Then Exit Sub
    Dim As Single pt
    If correct = 0 OrElse lr.shownSolution Then
        pt = 0
    ElseIf lr.attempts = 0 AndAlso lr.hintLevel = 0 Then
        pt = 1
    Else
        pt = 0.5
    End If
    lr.points(PtIdx()) = pt
    If lr.custom Then Exit Sub
    Dim As String lid = Course_Lesson(lr.lesson)->id
    If pt < 1 Then Prog_Missed(lid, lr.stepNo) Else Prog_Solved(lid, lr.stepNo)
End Sub

Private Function IsTest() As Long
    If lr.drill Then Return 0
    Return Course_Lesson(lr.lesson)->isTest
End Function

Private Sub Step_Correct(ByRef msg As String)
    lr.solved = 1
    lr.fbKind = 1
    lr.feedback = Utf8_Encode(&h2714) & " " & IIf(msg <> "", msg, Tr("les.correct"))
    Step_Score(1)
    Audio_Play(SND_SUCCESS)
End Sub

Private Sub Step_Wrong(ByRef msg As String)
    lr.attempts += 1
    lr.fbKind = 2
    lr.feedback = Utf8_Encode(&h2716) & " " & IIf(msg <> "", msg, Tr("les.wrong"))
    Audio_Play(SND_MISTAKE)
    ' in a test the first answer counts and the item is closed
    If IsTest() Then
        Step_Score(0)
        lr.solved = 1
    End If
End Sub

Private Sub Step_ShowSolution()
    Dim As CourseStep Ptr st = CurStep()
    lr.shownSolution = 1
    Select Case st->kind
    Case STEP_MOVE
        Dim As ChMove m
        If st->lineMoves <> "" Then
            ' play the rest of the line
            Dim As String lm = Trim(st->lineMoves) & " "
            Dim As Long a = 1, k = 0
            While a <= Len(lm)
                Dim As Long b = InStr(a, lm, " ")
                If b > a Then
                    If k >= lr.lineIdx Then
                        If Mv_FromUCI(lr.p, Course_LineFirst(Mid(lm, a, b - a)), m) Then Pos_MakeMove(lr.p, m): Bv_SetLastMove(lr.bv, m.from, m.dest)
                    End If
                    k += 1
                End If
                a = b + 1
            Wend
        ElseIf Course_SolutionMove(*st, lr.p, m) Then
            Bv_Animate(lr.bv, m, gNow)
            Pos_MakeMove(lr.p, m)
            Bv_SetLastMove(lr.bv, m.from, m.dest)
        End If
    Case STEP_SQUARE
        lr.found = ""
        Dim As String s = Trim(st->expect) & " "
        Dim As Long a = 1
        While a <= Len(s)
            Dim As Long b = InStr(a, s, " ")
            If b > a Then lr.found &= Mid(s, a, b - a) & " "
            a = b + 1
        Wend
    End Select
    Step_Score(0)
    lr.solved = 1
    lr.fbKind = 3
    Dim As String ex = Course_StepText(st->explain(), LangI())
    If ex = "" Then ex = Course_StepText(st->okMsg(), LangI())
    lr.feedback = Tr("les.solution") & IIf(ex <> "", " " & ex, "")
End Sub

Private Function FmtL(ByRef key As String, ByVal lang As Long, ByRef a1 As String, ByRef a2 As String = "") As String
    Dim As String s = TrL(key, lang)
    Dim As Long p = InStr(s, "{1}")
    If p > 0 Then s = Left(s, p - 1) & a1 & Mid(s, p + 3)
    p = InStr(s, "{2}")
    If p > 0 Then s = Left(s, p - 1) & a2 & Mid(s, p + 3)
    Return s
End Function

' Starts a daily-plan item in the lesson player. Returns False when it has no exercises.
Function Drill_Open(ByVal planIdx As Long) As Boolean
    If planIdx < 0 OrElse planIdx >= gPlan.n Then Return False
    Dim As PlanItem Ptr it = @gPlan.items(planIdx)
    lr.drill = it->kind: lr.planIdx = planIdx
    lr.drillN = 0: lr.drillIdx = 0: lr.custom = 0
    Select Case it->kind
    Case PI_MISSED, PI_PUZZLES, PI_ENDGAME
        For k As Long = 0 To it->count - 1
            Dim As Long li = Course_FindLesson(it->stepLes(k))
            If li >= 0 AndAlso it->stepNo(k) < Course_Lesson(li)->stepCount AndAlso lr.drillN < 16 Then
                lr.drillLes(lr.drillN) = li: lr.drillStep(lr.drillN) = it->stepNo(k): lr.drillN += 1
            End If
        Next
        lr.drillTitle = Tr(IIf(it->kind = PI_MISSED, "plan.missed", IIf(it->kind = PI_ENDGAME, "plan.endgame", "plan.puzzles")))
    Case PI_REVIEW
        Dim As Long li = Course_FindLesson(it->lessonId)
        If li >= 0 Then
            For s As Long = 0 To Course_Lesson(li)->stepCount - 1
                If Course_Step(li, s)->graded AndAlso lr.drillN < 16 Then
                    lr.drillLes(lr.drillN) = li: lr.drillStep(lr.drillN) = s: lr.drillN += 1
                End If
            Next
            lr.drillTitle = TrF("plan.review", Course_Lesson(li)->title(LangI()))
        End If
    Case PI_DRILL
        Dim As String mv = Trim(Tut_OpeningMoves(it->opening)) & " "
        Dim As String w(0 To 63)
        Dim As Long n = 0, a = 1
        While a <= Len(mv) AndAlso n < 64
            Dim As Long b = InStr(a, mv, " ")
            If b > a Then w(n) = Mid(mv, a, b - a): n += 1
            a = b + 1
        Wend
        If n >= 3 Then
            Dim As ChPos p
            Pos_SetStart(p)
            ' on odd days the learner plays Black: start after White's first move
            Dim As Long first = IIf(Prog_Today() Mod 2 = 1 AndAlso n >= 4, 1, 0)
            Dim As ChMove m
            If first Then Mv_FromUCI(p, w(0), m): Pos_MakeMove(p, m)
            ' the line may end with the computer's move: it is played and the drill is done
            Dim As Long cnt = n - first
            Dim As CourseStep blank
            lr.cstep = blank
            With lr.cstep
                .kind = STEP_MOVE
                .fen = Pos_ToFEN(p)
                .graded = 1
                For k As Long = 0 To cnt - 1: .lineMoves &= IIf(k > 0, " ", "") & w(first + k): Next
                For L1 As Long = 0 To 1
                    Dim As String side1 = TrL(IIf(first, "side.black", "side.white"), L1)
                    .txt(L1) = FmtL("plan.drill.text", L1, Tut_OpeningName(it->opening, L1), side1) & Chr(10) & Tut_OpeningPlan(it->opening, L1)
                    .hint(L1) = TrL("plan.drill.hint", L1)
                    .okMsg(L1) = FmtL("plan.drill.ok", L1, Tut_OpeningName(it->opening, L1))
                    .wrongMsg(L1) = TrL("plan.drill.wrong", L1)
                Next
            End With
            lr.custom = 1
            lr.drillN = 1
            lr.drillLes(0) = 0: lr.drillStep(0) = 0
            lr.drillTitle = TrF("plan.drill", Tut_OpeningName(it->opening, LangI()))
        End If
    End Select
    If lr.drillN = 0 Then lr.drill = 0: Return False
    For i As Long = 0 To 199: lr.points(i) = -1: Next
    lr.finished = 0: lr.summary = ""
    lr.lesson = lr.drillLes(0): lr.stepNo = lr.drillStep(0)
    Step_Setup()
    Return True
End Function

Private Function DrillHistKind(ByVal kind As Long) As String
    Select Case kind
    Case PI_MISSED: Return "missed"
    Case PI_REVIEW: Return "review"
    Case PI_PUZZLES: Return "puzzles"
    Case PI_ENDGAME: Return "endgame"
    End Select
    Return "drill"
End Function

Private Sub Drill_Finish()
    Dim As Single got = 0
    For i As Long = 0 To lr.drillN - 1
        If lr.points(i) > 0 Then got += lr.points(i)
    Next
    lr.gradedN = lr.drillN
    lr.score = CLng(got * 100 / lr.drillN)
    lr.finished = 1
    lr.summary = TrF("plan.drillresult", Bidi_Iso(Str(CLng(got * 10) / 10)), Bidi_Iso(Str(lr.drillN)), Bidi_Iso(lr.score & "%"))
    Dim As String detail
    If lr.drill = PI_REVIEW Then
        ' a review counts as a new attempt at the lesson and sets the next review date
        Dim As String lid = Course_Lesson(lr.drillLes(0))->id
        Prog_LessonFinished(lid, lr.score)
        lr.summary &= !"\n" & TrF("les.review", Bidi_Iso(Prog_DayText(Prog_Get(lid)->dueDay)))
        detail = lid
    ElseIf lr.drill = PI_DRILL Then
        detail = Str(gPlan.items(lr.planIdx).opening)
    Else
        detail = Str(lr.drillN)
    End If
    If lr.drill = PI_MISSED AndAlso lr.score < 100 Then lr.summary &= !"\n" & Tr("plan.missedagain")
    Hist_Add(DrillHistKind(lr.drill), detail, Str(lr.score))
    If lr.planIdx >= 0 AndAlso lr.planIdx < gPlan.n Then gPlan.items(lr.planIdx).done = 1
    If Not Prog_Save() Then Ui_Toast(Tr("err.progress"), TOAST_BAD)
    Hist_Save()
    Plan_Save()
    Audio_Play(IIf(lr.score >= PASS_SCORE, SND_GAMEEND, SND_MISTAKE))
End Sub

Private Sub Lesson_Finish()
    If lr.drill Then Drill_Finish(): Exit Sub
    Dim As Single got = 0
    Dim As Long n = 0
    Dim As CourseLesson Ptr L = Course_Lesson(lr.lesson)
    For s As Long = 0 To L->stepCount - 1
        If Course_Step(lr.lesson, s)->graded Then
            n += 1
            If lr.points(s) > 0 Then got += lr.points(s)
        End If
    Next
    lr.gradedN = n
    lr.score = IIf(n > 0, CLng(got * 100 / n), 100)
    lr.finished = 1
    If L->moduleId = "PLACE" Then
        ' a lesson is known when every item covering it was answered correctly at once
        Dim As String known, notKnown
        For s As Long = 0 To L->stepCount - 1
            Dim As CourseStep Ptr st = Course_Step(lr.lesson, s)
            Dim As String c = Trim(st->covers) & " "
            Dim As Long a = 1
            While a <= Len(c)
                Dim As Long b = InStr(a, c, " ")
                Dim As String w = Mid(c, a, b - a)
                If w <> "" Then
                    If lr.points(s) < 1 Then
                        If InStr(" " & notKnown & " ", " " & w & " ") = 0 Then notKnown &= w & " "
                    ElseIf InStr(" " & known & " ", " " & w & " ") = 0 Then
                        known &= w & " "
                    End If
                End If
                a = b + 1
            Wend
        Next
        Dim As Long cnt = 0
        Dim As String names
        Dim As String kk = known
        Dim As Long a = 1
        While a <= Len(kk)
            Dim As Long b = InStr(a, kk, " ")
            Dim As String w = Mid(kk, a, b - a)
            If w <> "" AndAlso InStr(" " & notKnown & " ", " " & w & " ") = 0 Then
                Prog_TestedOut(w)
                cnt += 1
                names &= IIf(names = "", "", ", ") & w
            End If
            a = b + 1
        Wend
        lr.summary = TrF("les.placement.result", Str(cnt), IIf(names <> "", Bidi_Iso(names), "-"))
        Hist_Add("placement", L->id, Str(lr.score), Str(cnt))
    Else
        Prog_LessonFinished(L->id, lr.score)
        Dim As LessonProgress Ptr lp = Prog_Get(L->id)
        If lr.score >= PASS_SCORE Then
            lr.summary = TrF("les.passed", Bidi_Iso(lr.score & "%"))
        Else
            lr.summary = TrF("les.notpassed", Bidi_Iso(lr.score & "%"), Bidi_Iso(PASS_SCORE & "%"))
        End If
        lr.summary &= !"\n" & TrF("les.review", Bidi_Iso(Prog_DayText(lp->dueDay)))
        Hist_Add("lesson", L->id, Str(lr.score))
        For k As Long = 0 To gPlan.n - 1
            If gPlan.items(k).kind = PI_LESSON AndAlso gPlan.items(k).lessonId = L->id AndAlso gPlan.day = Prog_Today() Then gPlan.items(k).done = 1
        Next
        Plan_Save()
        ' weak results: suggest the missed items' lesson again, otherwise the next lesson
    End If
    If Not Prog_Save() Then Ui_Toast(Tr("err.progress"), TOAST_BAD)
    Hist_Save()
    Audio_Play(IIf(lr.score >= PASS_SCORE, SND_GAMEEND, SND_MISTAKE))
End Sub

Private Sub Step_Next()
    If lr.drill Then
        If lr.drillIdx + 1 >= lr.drillN Then
            Drill_Finish()
        Else
            lr.drillIdx += 1
            lr.lesson = lr.drillLes(lr.drillIdx): lr.stepNo = lr.drillStep(lr.drillIdx)
            Step_Setup()
        End If
        Exit Sub
    End If
    If lr.stepNo + 1 >= Course_Lesson(lr.lesson)->stepCount Then
        Lesson_Finish()
    Else
        lr.stepNo += 1
        Step_Setup()
        If Not Prog_Save() Then Ui_Toast(Tr("err.progress"), TOAST_BAD)
    End If
End Sub

' handles a move played on the board in a move exercise
' engine search for a play-out step (1 = reply, 2 = hint); starts when the engine is ready
Private Sub Play_Request(ByVal kind As Long)
    lr.playThinking = kind
    lr.playPending = 1
End Sub

Private Sub Play_Restart()
    If Eng_IsThinking(gEng) Then Eng_Stop(gEng)
    lr.p = lr.startPos
    lr.playMoves = 0: lr.playOver = 0: lr.playThinking = 0: lr.playPending = 0: lr.playHint = ""
    lr.attempts += 1
    lr.feedback = "": lr.fbKind = 0
    Bv_SetLastMove(lr.bv, -1, -1)
End Sub

' checks the goal after a move; asks for the engine's reply when the game goes on
Private Sub Play_Check()
    Dim As CourseStep Ptr st = CurStep()
    Dim As String rk
    Dim As Long r = Course_PlayStatus(*st, lr.startPos, lr.p, lr.playSide, lr.playMoves, rk)
    If r = 1 Then
        Dim As String okm = Course_StepText(st->okMsg(), LangI())
        Step_Correct(Tr(rk) & IIf(okm <> "", " " & okm, ""))
    ElseIf r = -1 Then
        lr.playOver = 1
        lr.fbKind = 2
        lr.feedback = Utf8_Encode(&h2716) & " " & Tr(rk) & " " & Tr(IIf(IsTest(), "play.testover", "play.tryagain"))
        Audio_Play(SND_MISTAKE)
        If IsTest() Then Step_Score(0): lr.solved = 1
    ElseIf lr.p.side <> lr.playSide Then
        Play_Request(1)
    End If
End Sub

' called every frame for a play-out step
Private Sub Play_Tick()
    If lr.playThinking = 0 Then Exit Sub
    gUi.anim = 1
    If gEng.state = ENG_FAILED Then
        lr.playThinking = 0: lr.playPending = 0
        lr.fbKind = 2: lr.feedback = Tr("play.noengine")
        Exit Sub
    End If
    If lr.playPending Then
        If gEng.state <> ENG_READY OrElse Eng_IsThinking(gEng) Then Exit Sub
        Eng_SetOption(gEng, "UCI_LimitStrength", "false")
        Eng_SetOption(gEng, "MultiPV", "1")
        If Eng_Go(gEng, Pos_ToFEN(lr.p), "", LIM_MOVETIME, IIf(lr.playThinking = 2, 800, 500)) Then lr.playPending = 0
        Exit Sub
    End If
    If gEng.searchDone = 0 OrElse gEng.state <> ENG_READY Then Exit Sub
    Dim As Long kind = lr.playThinking
    lr.playThinking = 0
    Dim As ChMove m
    ' the engine only suggests: its move must be legal here
    If Not Mv_FromUCI(lr.p, gEng.bestmove, m) Then lr.fbKind = 2: lr.feedback = Tr("play.noengine"): Exit Sub
    If kind = 2 Then
        lr.playHint = gEng.bestmove
    Else
        Bv_Animate(lr.bv, m, gNow)
        Pos_MakeMove(lr.p, m)
        Bv_SetLastMove(lr.bv, m.from, m.dest)
        Audio_Play(SND_MOVE)
        Play_Check()
    End If
End Sub

Private Sub Step_UserMove(ByRef m As ChMove)
    Dim As CourseStep Ptr st = CurStep()
    Dim As String uci = Mv_ToUCI(m)
    If st->kind = STEP_PLAY Then
        Pos_MakeMove(lr.p, m)
        Bv_SetLastMove(lr.bv, m.from, m.dest)
        Audio_Play(SND_MOVE)
        lr.playMoves += 1
        lr.playHint = ""
        lr.feedback = "": lr.fbKind = 0
        Play_Check()
        Exit Sub
    End If
    If st->lineMoves <> "" Then
        Dim As String w(0 To 63)
        Dim As String lm = Trim(st->lineMoves) & " "
        Dim As Long a = 1, n = 0
        While a <= Len(lm) AndAlso n < 64
            Dim As Long b = InStr(a, lm, " ")
            If b > a Then w(n) = Mid(lm, a, b - a): n += 1
            a = b + 1
        Wend
        If Course_LineTokMatches(w(lr.lineIdx), uci) Then
            Pos_MakeMove(lr.p, m)
            Bv_SetLastMove(lr.bv, m.from, m.dest)
            Audio_Play(SND_MOVE)
            lr.lineIdx += 1
            If lr.lineIdx >= n Then
                Step_Correct(Course_StepText(st->okMsg(), LangI()))
            Else
                lr.replyAt = gNow + 0.6
                lr.feedback = Utf8_Encode(&h2714) & " " & Tr("les.goodcontinue"): lr.fbKind = 1
            End If
        Else
            Dim As String sp = Course_SpecificFeedback(*st, uci, LangI())
            Step_Wrong(IIf(sp <> "", sp, Course_StepText(st->wrongMsg(), LangI())))
        End If
        Exit Sub
    End If
    If Course_MatchMove(*st, lr.p, m) Then
        Pos_MakeMove(lr.p, m)
        Bv_SetLastMove(lr.bv, m.from, m.dest)
        Step_Correct(Course_StepText(st->okMsg(), LangI()))
    Else
        ' show the wrong move for a moment, then put the position back
        Dim As String sp = Course_SpecificFeedback(*st, uci, LangI())
        If sp = "" Then sp = Course_StepText(st->wrongMsg(), LangI())
        Pos_MakeMove(lr.p, m)
        Bv_SetLastMove(lr.bv, m.from, m.dest)
        lr.revertAt = gNow + 1.3
        Step_Wrong(sp)
    End If
End Sub

Sub LessonPlayer_Frame()
    Dim As Long top = App_TopBar()
    Dim As CourseLesson Ptr L = Course_Lesson(lr.lesson)
    If L = 0 Then App_Go(SCR_COURSE): Exit Sub
    Dim As CourseStep Ptr st = CurStep()
    Dim As Long lang = LangI()
    ' timed actions: automatic reply in a line, putting back a wrong move
    If lr.replyAt > 0 Then
        gUi.anim = 1
        If gNow >= lr.replyAt Then
            lr.replyAt = 0
            Dim As String lm = Trim(st->lineMoves) & " "
            Dim As Long a = 1, k = 0
            While a <= Len(lm)
                Dim As Long b = InStr(a, lm, " ")
                If b > a Then
                    If k = lr.lineIdx Then
                        Dim As ChMove m
                        If Mv_FromUCI(lr.p, Mid(lm, a, b - a), m) Then
                            Bv_Animate(lr.bv, m, gNow)
                            Pos_MakeMove(lr.p, m)
                            Bv_SetLastMove(lr.bv, m.from, m.dest)
                            Audio_Play(SND_MOVE)
                        End If
                        lr.lineIdx += 1
                        Exit While
                    End If
                    k += 1
                End If
                a = b + 1
            Wend
            lr.feedback = Tr("les.yourturn"): lr.fbKind = 3
            ' an opening drill can end with the computer's move
            If lr.custom AndAlso lr.lineIdx >= Course_LineLen(*st) Then Step_Correct(Course_StepText(st->okMsg(), lang))
        End If
    End If
    If lr.revertAt > 0 Then
        gUi.anim = 1
        If gNow >= lr.revertAt Then
            lr.revertAt = 0
            If lr.solved = 0 OrElse IsTest() = 0 Then
                lr.p = lr.startPos
                Bv_SetLastMove(lr.bv, -1, -1)
            End If
        End If
    End If
    Dim As Long m = Ui_S(16)
    Dim As Long bs = 0
    If lr.hasBoard AndAlso lr.finished = 0 Then
        bs = gCv.h - top - 2 * m - Ui_S(12)
        If bs > gCv.w * 55 \ 100 Then bs = gCv.w * 55 \ 100
        bs = ((bs - Ui_S(12)) \ 8) * 8
        lr.bv.x = Ui_MirX(m + Ui_S(6), bs, 0, gCv.w)
        lr.bv.y = top + m + Ui_S(6)
        lr.bv.size = bs
        lr.bv.showCoords = 1
        lr.bv.showLegal = gSet.showLegal
        lr.bv.showArrows = 1
        lr.bv.autoQueen = 0
        lr.bv.interactive = IIf(st->kind = STEP_MOVE AndAlso lr.solved = 0 AndAlso lr.revertAt = 0 AndAlso lr.replyAt = 0, 1, 0)
        If st->kind = STEP_PLAY Then
            Play_Tick()
            lr.bv.interactive = IIf(lr.solved = 0 AndAlso lr.playThinking = 0 AndAlso lr.playOver = 0 AndAlso lr.p.side = lr.playSide, 1, 0)
        End If
        lr.bv.sideMask = IIf(lr.p.side = CLR_WHITE, 1, 2)
        ApplyMarks(*st)
        ' hint level 2: highlight the piece / one square
        If lr.hintLevel >= 2 AndAlso lr.solved = 0 Then
            If st->kind = STEP_MOVE Then
                Dim As ChMove hm
                Dim As ChPos hp = lr.p
                If st->lineMoves <> "" Then
                    Dim As String lm = Trim(st->lineMoves) & " "
                    Dim As Long a = 1, k = 0
                    While a <= Len(lm)
                        Dim As Long b = InStr(a, lm, " ")
                        If b > a Then
                            If k = lr.lineIdx Then
                                If Mv_FromUCI(hp, Course_LineFirst(Mid(lm, a, b - a)), hm) Then Bv_AddMark(lr.bv, hm.from, &hA0E3C02B, 1)
                                Exit While
                            End If
                            k += 1
                        End If
                        a = b + 1
                    Wend
                ElseIf Course_SolutionMove(*st, hp, hm) Then
                    Bv_AddMark(lr.bv, hm.from, &hA0E3C02B, 1)
                End If
            ElseIf st->kind = STEP_SQUARE Then
                Bv_AddMark(lr.bv, Sq_Parse(Left(Trim(st->expect), 2)), &hA0E3C02B, 1)
            End If
        End If
        If st->kind = STEP_PLAY AndAlso lr.playHint <> "" Then
            Dim As ChMove hm2
            If Mv_FromUCI(lr.p, lr.playHint, hm2) Then Bv_AddArrow(lr.bv, hm2.from, hm2.dest, &hC0E3C02B)
        End If
        Dim As ChMove um
        If Bv_Frame(lr.bv, lr.p, um, gNow) Then Step_UserMove(um)
        ' square clicks
        If st->kind = STEP_SQUARE AndAlso lr.solved = 0 Then
            Dim As Long cs = Bv_ClickedSquare(lr.bv)
            If cs >= 0 Then
                Dim As String nm = Sq_Name(cs)
                If InStr(" " & st->expect & " ", " " & nm & " ") > 0 Then
                    If InStr(lr.found, nm) = 0 Then lr.found &= nm & " "
                    lr.wrongSq = -1
                    Dim As Long need = 0, have = 0
                    Dim As String ex = Trim(st->expect) & " "
                    Dim As Long a = 1
                    While a <= Len(ex)
                        Dim As Long b = InStr(a, ex, " ")
                        If b > a Then
                            need += 1
                            If InStr(lr.found, Mid(ex, a, b - a)) > 0 Then have += 1
                        End If
                        a = b + 1
                    Wend
                    If have >= need Then
                        Step_Correct(Course_StepText(st->okMsg(), lang))
                    Else
                        lr.feedback = TrF("les.squaresleft", Str(need - have)): lr.fbKind = 1
                        Audio_Play(SND_CLICK)
                    End If
                Else
                    lr.wrongSq = cs
                    Step_Wrong(Course_StepText(st->wrongMsg(), lang))
                End If
            End If
        End If
    End If

    ' ---- panel
    Dim As Long pxL = IIf(bs > 0, m + Ui_S(6) + bs + Ui_S(28), m)
    Dim As Long pw = gCv.w - pxL - m
    If bs = 0 Then
        ' no board: a centred reading column
        pw = Ui_S(860)
        If pw > gCv.w - 2 * m Then pw = gCv.w - 2 * m
        pxL = (gCv.w - pw) \ 2
    End If
    Dim As Long px = Ui_MirX(pxL, pw, 0, gCv.w), py = top + m
    Dim As Long ph = gCv.h - top - 2 * m
    Ui_Panel(px, py, pw, ph)
    Dim As Long ix = px + Ui_S(18), iw = pw - Ui_S(36)
    Dim As Long y = py + Ui_S(12)
    Dim As String ttl = IIf(lr.drill, Utf8_Encode(&h2600) & "  " & lr.drillTitle, L->id & "  " & Utf8_Encode(&h00B7) & "  " & L->title(lang))
    Ui_Label(ix, y, iw, Ui_S(34), ttl, FS_LARGE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    y += Ui_S(38)
    ' step progress (number + bar)
    Dim As Long total = IIf(lr.drill, lr.drillN, L->stepCount)
    Dim As Long curI = IIf(lr.drill, lr.drillIdx, lr.stepNo)
    If lr.finished = 0 Then
        Dim As String ptxt = TrF(IIf(lr.drill, "plan.itemof", "les.stepof"), Bidi_Iso((curI + 1) & "/" & total)) & IIf(IsTest(), "   " & Tr("les.testmode"), "")
        If lr.drill AndAlso lr.custom = 0 Then ptxt &= "   " & Utf8_Encode(&h00B7) & "   " & TrF("plan.fromlesson", L->id & " " & L->title(lang))
        Ui_Label(ix, y, iw, Ui_S(22), ptxt, FS_SMALL, gTheme.textDim)
        y += Ui_S(24)
        Cv_FillRoundRect(gCv, ix, y, iw, Ui_S(6), Ui_S(3), gTheme.border)
        Dim As Long fw = iw * (curI + IIf(lr.solved, 1, 0)) \ total
        If fw > 0 Then Cv_FillRoundRect(gCv, Ui_MirX(ix, fw, ix, iw), y, fw, Ui_S(6), Ui_S(3), gTheme.accent)
        y += Ui_S(16)
    End If
    Dim As Long bh = Ui_S(42), bgap = Ui_S(10)
    Dim As Long btnY = py + ph - Ui_S(14) - bh
    If lr.finished Then
        y += Ui_S(10)
        Dim As String fk = IIf(lr.drill, "plan.finished", "les.finished")
        Ui_Label(ix, y, iw, Ui_S(40), IIf(lr.score >= PASS_SCORE OrElse (lr.drill = 0 AndAlso L->moduleId = "PLACE"), Tr(fk), Tr(fk & "weak")), FS_TITLE, IIf(lr.score >= PASS_SCORE, gTheme.good, gTheme.warn), ALIGN_START, FACE_BOLD)
        y += Ui_S(52)
        y += Ui_TextBlock(ix, y, iw, lr.summary, FS_BODY, gTheme.text) + Ui_S(16)
        Dim As Long cw = (iw - 2 * bgap) \ 3
        If lr.drill Then
            Dim As Long cw2 = (iw - bgap) \ 2
            If Ui_Button("les.toplan", Ui_MirX(ix, cw2, ix, iw), btnY, cw2, bh, Tr("plan.backtoplan"), BTN_PRIMARY) OrElse Ui_KeyPressed(KEY_ESC) OrElse Ui_KeyPressed(KEY_ENTER) Then App_Go(SCR_TODAY)
            If Ui_Button("les.tocourse", Ui_MirX(ix + cw2 + bgap, cw2, ix, iw), btnY, cw2, bh, Tr("les.tocourse"), BTN_NORMAL) Then App_Go(SCR_COURSE)
            Exit Sub
        End If
        Dim As Long nxt = Course_NextRecommended()
        If nxt >= 0 AndAlso L->moduleId <> "PLACE" Then
            If Ui_Button("les.next", Ui_MirX(ix, cw, ix, iw), btnY, cw, bh, Tr("les.nextlesson"), BTN_PRIMARY, 1, Course_Lesson(nxt)->title(lang)) Then Lesson_Open(nxt, 0)
        End If
        If Ui_Button("les.again", Ui_MirX(ix + cw + bgap, cw, ix, iw), btnY, cw, bh, Tr("les.again"), BTN_NORMAL) Then Lesson_Open(lr.lesson, 0)
        If Ui_Button("les.tocourse", Ui_MirX(ix + 2 * (cw + bgap), cw, ix, iw), btnY, cw, bh, Tr("les.tocourse"), BTN_NORMAL) OrElse Ui_KeyPressed(KEY_ESC) Then App_Go(SCR_COURSE)
        Exit Sub
    End If
    ' objective at the start of the lesson
    If lr.stepNo = 0 AndAlso lr.drill = 0 AndAlso L->objective(lang) <> "" Then
        Dim As String ob = Tr("les.objective") & " " & L->objective(lang)
        Dim As Long oh = Ui_TextHeight(ob, FS_BODY, iw - Ui_S(24))
        Cv_FillRoundRect(gCv, ix, y, iw, oh + Ui_S(16), Ui_S(8), Col_Mix(gTheme.panelAlt, gTheme.accent, 0.10))
        Ui_TextBlock(ix + Ui_S(12), y + Ui_S(8), iw - Ui_S(24), ob, FS_BODY, gTheme.text)
        y += oh + Ui_S(26)
    End If
    ' scrollable text area: step text + choices + feedback
    Dim As Long areaY = y, areaH = btnY - Ui_S(12) - y
    Static As Long contentH
    Dim As Long off = Ui_ScrollBegin("les.text", px + 2, areaY, pw - 4, areaH, contentH)
    Dim As Long ty = areaY - off
    ty += Ui_TextBlock(ix, ty, iw, Course_StepText(st->txt(), lang), FS_LARGE, gTheme.text) + Ui_S(14)
    If st->kind = STEP_CHOICE Then
        Dim As String opts = Course_StepText(st->opts(), lang) & "|"
        Dim As Long k = 1, a = 1
        While a <= Len(opts)
            Dim As Long b = InStr(a, opts, "|")
            Dim As String o = Trim(Mid(opts, a, b - a))
            a = b + 1
            If o = "" Then Continue While
            Dim As Long isWrong = IIf(InStr(lr.choiceWrong, "|" & k & "|") > 0, 1, 0)
            Dim As Long isRight = IIf(lr.solved AndAlso k = st->answer, 1, 0)
            Dim As String lab = IIf(isRight, Utf8_Encode(&h2714) & "  ", IIf(isWrong, Utf8_Encode(&h2716) & "  ", "")) & o
            Dim As Long kind = IIf(isRight, BTN_SELECTED, IIf(isWrong, BTN_DANGER, BTN_NORMAL))
            If Ui_Button("les.opt" & k, ix, ty, iw, Ui_S(44), lab, kind, IIf(lr.solved OrElse isWrong, 0, 1)) Then
                If k = st->answer Then
                    Dim As String ex = Course_StepText(st->explain(), lang)
                    Step_Correct(IIf(ex <> "", ex, Course_StepText(st->okMsg(), lang)))
                Else
                    lr.choiceWrong &= IIf(lr.choiceWrong = "", "|", "") & k & "|"
                    Dim As String w1 = Course_StepText(st->wrongMsg(), lang)
                    Step_Wrong(w1)
                    If IsTest() Then
                        Dim As String ex = Course_StepText(st->explain(), lang)
                        If ex <> "" Then lr.feedback &= " " & ex
                    End If
                End If
            End If
            ty += Ui_S(52)
            k += 1
        Wend
    End If
    If st->kind = STEP_PLAY Then
        ' goal and moves (number + text), engine status
        Dim As String gl = TrF("play.goal." & st->goal, Bidi_Iso(Str(st->maxMoves))) & "  " & TrF("play.movesmade", Bidi_Iso(lr.playMoves & "/" & st->maxMoves))
        If lr.playThinking = 1 Then gl &= !"\n" & Tr("play.thinking")
        If lr.playThinking = 2 Then gl &= !"\n" & Tr("play.findinghint")
        ty += Ui_TextBlock(ix, ty, iw, gl, FS_BODY, gTheme.accent) + Ui_S(12)
    End If
    ' hint text
    If lr.hintLevel >= 1 AndAlso lr.solved = 0 Then
        Dim As String ht = Course_StepText(st->hint(), lang)
        If ht = "" Then ht = Tr("les.nohinttext")
        Dim As String hl = Utf8_Encode(&h2139) & " " & ht & IIf(lr.hintLevel >= 2 AndAlso st->kind <> STEP_PLAY, "  " & Tr("les.hint2shown"), "")
        Dim As Long hh = Ui_TextHeight(hl, FS_BODY, iw - Ui_S(24))
        Cv_FillRoundRect(gCv, ix, ty, iw, hh + Ui_S(16), Ui_S(8), Col_Mix(gTheme.panelAlt, gTheme.warn, 0.10))
        Ui_TextBlock(ix + Ui_S(12), ty + Ui_S(8), iw - Ui_S(24), hl, FS_BODY, gTheme.text)
        ty += hh + Ui_S(26)
    End If
    ' feedback (symbol + text, not colour alone)
    If lr.feedback <> "" Then
        Dim As Long fh = Ui_TextHeight(lr.feedback, FS_BODY, iw - Ui_S(24))
        Dim As ULong fcol = IIf(lr.fbKind = 1, gTheme.good, IIf(lr.fbKind = 2, gTheme.danger, gTheme.accent))
        Cv_FillRoundRect(gCv, ix, ty, iw, fh + Ui_S(16), Ui_S(8), Col_Mix(gTheme.panel, fcol, 0.12))
        Cv_FillRoundRect(gCv, IIf(gUi.rtl, ix + iw - Ui_S(6), ix), ty, Ui_S(6), fh + Ui_S(16), Ui_S(3), fcol)
        Ui_TextBlock(ix + Ui_S(14), ty + Ui_S(8), iw - Ui_S(28), lr.feedback, FS_BODY, gTheme.text)
        ty += fh + Ui_S(26)
    End If
    contentH = ty + off - areaY
    Ui_ScrollEnd()
    ' ---- buttons: hint / solution | back | next
    Dim As Long cw = (iw - 3 * bgap) \ 4
    Dim As Long practice = IIf(st->kind <> STEP_TEXT AndAlso st->kind <> STEP_CHOICE, 1, 0)
    If IsTest() = 0 AndAlso lr.solved = 0 AndAlso st->kind <> STEP_TEXT Then
        If st->kind = STEP_PLAY Then
            ' hint: first the text, then the engine's suggestion for the current position
            Dim As String hlab2 = IIf(lr.hintLevel = 0, Tr("les.hint"), Tr("play.showmove"))
            If Ui_Button("les.hintbtn", Ui_MirX(ix, cw, ix, iw), btnY, cw, bh, hlab2, BTN_NORMAL, IIf(lr.playThinking = 0 AndAlso lr.playOver = 0, 1, 0), Tr("tip.playhint")) Then
                If lr.hintLevel = 0 Then lr.hintLevel = 1 Else lr.hintLevel = 2: Play_Request(2)
            End If
        ElseIf practice Then
            Dim As String hlab = IIf(lr.hintLevel = 0, Tr("les.hint"), IIf(lr.hintLevel = 1, Tr("les.hintmore"), Tr("les.showsolution")))
            If Ui_Button("les.hintbtn", Ui_MirX(ix, cw, ix, iw), btnY, cw, bh, hlab, BTN_NORMAL, 1, Tr("tip.leshint")) Then
                If lr.hintLevel < 2 Then lr.hintLevel += 1 Else Step_ShowSolution()
            End If
        Else
            If Ui_Button("les.hintbtn", Ui_MirX(ix, cw, ix, iw), btnY, cw, bh, Tr("les.hint"), BTN_NORMAL, IIf(lr.hintLevel = 0, 1, 0)) Then lr.hintLevel = 1
        End If
        If Ui_Button("les.skip", Ui_MirX(ix + cw + bgap, cw, ix, iw), btnY, cw, bh, Tr("les.skip"), BTN_FLAT, 1, Tr("tip.lesskip")) Then
            Step_Score(0)
            Step_Next()
        End If
    End If
    If st->kind = STEP_PLAY AndAlso lr.solved = 0 AndAlso IsTest() = 0 Then
        If Ui_Button("les.restart", Ui_MirX(ix + 2 * (cw + bgap), cw, ix, iw), btnY, cw, bh, Tr("play.restart"), IIf(lr.playOver, BTN_PRIMARY, BTN_NORMAL), 1, Tr("tip.playrestart")) Then Play_Restart()
    ElseIf lr.stepNo > 0 AndAlso IsTest() = 0 AndAlso lr.drill = 0 Then
        If Ui_Button("les.back", Ui_MirX(ix + 2 * (cw + bgap), cw, ix, iw), btnY, cw, bh, Tr("les.prev"), BTN_NORMAL) Then
            lr.stepNo -= 1
            Step_Setup()
        End If
    End If
    If Ui_Button("les.nextstep", Ui_MirX(ix + 3 * (cw + bgap), cw, ix, iw), btnY, cw, bh, IIf(curI + 1 >= total, Tr("les.finish"), Tr("les.next")), BTN_PRIMARY, lr.solved, IIf(lr.solved, "", Tr("tip.lesnext"))) OrElse (CBool(lr.solved <> 0) AndAlso Ui_KeyPressed(KEY_ENTER)) Then
        Step_Next()
    End If
    If Ui_KeyPressed(KEY_ESC) Then
        Prog_Save()
        App_Go(IIf(lr.drill, SCR_TODAY, SCR_COURSE))
    End If
End Sub
