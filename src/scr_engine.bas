' scr_engine.bas - chess engine setup: choice, file browser, detection, test, options
' (included by chessteacher.bas)

Dim Shared As UciEngine engTest
Dim Shared As Long engTestPhase          ' 0 idle, 1 starting, 2 searching, 3 done, 4 failed
Dim Shared As Double engTestT0
Dim Shared As String engTestResult
Dim Shared As String engFound(Any)
Dim Shared As Long engFoundN = -1
Dim Shared As String engPathEdit
Dim Shared As Long engPathInit

' ---- simple file browser ----
Dim Shared As Long fbOpen
Dim Shared As String fbDir, fbPick
Dim Shared As String fbNames(Any)
Dim Shared As Long fbIsDir(Any), fbN, fbSel

#ifdef __FB_WIN32__
Const PSEP = "\"
#else
Const PSEP = "/"
#endif

Private Sub FB_List(ByRef d As String)
    fbDir = d
    fbN = 0
    ReDim fbNames(0 To 63): ReDim fbIsDir(0 To 63)
    Dim As String f = Dir(Path_Join(d, "*"), fbDirectory Or fbNormal Or fbReadOnly Or fbHidden)
    While f <> ""
        If f <> "." AndAlso f <> ".." AndAlso Left(f, 1) <> "." Then
            If fbN > UBound(fbNames) Then ReDim Preserve fbNames(0 To fbN * 2): ReDim Preserve fbIsDir(0 To fbN * 2)
            fbNames(fbN) = f
            fbIsDir(fbN) = IIf(Dir_Exists(Path_Join(d, f)), 1, 0)
            fbN += 1
        End If
        f = Dir()
    Wend
    ' folders first, then files, each alphabetically
    For i As Long = 1 To fbN - 1
        Dim As Long j = i
        While j > 0 AndAlso (fbIsDir(j - 1) < fbIsDir(j) OrElse (fbIsDir(j - 1) = fbIsDir(j) AndAlso LCase(fbNames(j - 1)) > LCase(fbNames(j))))
            Swap fbNames(j - 1), fbNames(j): Swap fbIsDir(j - 1), fbIsDir(j)
            j -= 1
        Wend
    Next
    fbSel = -1
End Sub

Private Function FB_Parent(ByRef d As String) As String
    Dim As String q = d
    While Len(q) > 1 AndAlso (Right(q, 1) = "/" OrElse Right(q, 1) = "\")
        q = Left(q, Len(q) - 1)
    Wend
    Dim As Long k = InStrRev(q, Any "/\")
    If k <= 0 Then Return q
    If k = 1 Then Return "/"
    If Mid(q, k - 1, 1) = ":" Then Return Left(q, k)
    Return Left(q, k - 1)
End Function

' Returns 1 when a file was chosen (fbPick), -1 when cancelled, 0 while open.
Private Function FB_Dialog() As Long
    Dim As Long bh = Ui_S(40)
    Dim As URect r = Ui_DialogBegin(Ui_S(760), Ui_S(560), Tr("fb.title"))
    Dim As Long y = r.y
    Dim As Long upW = Ui_S(110)
    If Ui_Button("fb.up", Ui_MirX(r.x, upW, r.x, r.w), y, upW, bh, Tr("fb.up"), BTN_NORMAL, 1, Tr("tip.fbup")) Then FB_List(FB_Parent(fbDir))
    Dim As String pathEdit = fbDir
    Dim As Long fr = Ui_TextField("fb.path", Ui_MirX(r.x + upW + Ui_S(10), r.w - upW - Ui_S(10), r.x, r.w), y, r.w - upW - Ui_S(10), bh, pathEdit, "", 0, 400)
    If fr = 2 Then
        If Dir_Exists(pathEdit) Then
            FB_List(pathEdit)
        ElseIf File_Exists(pathEdit) Then
            fbPick = pathEdit
            Return 1
        End If
    End If
    y += bh + Ui_S(10)
    Dim As Long listH = r.h - (y - r.y) - bh - Ui_S(16)
    Dim As Long rowH = Ui_S(32)
    Cv_FillRoundRect(gCv, r.x, y, r.w, listH, Ui_S(6), gTheme.inputBg)
    Dim As Long off = Ui_ScrollBegin("fb.list", r.x, y, r.w, listH, fbN * rowH + Ui_S(8))
    For i As Long = 0 To fbN - 1
        Dim As Long ry = y + Ui_S(4) + i * rowH - off
        If ry + rowH < y OrElse ry > y + listH Then Continue For
        ' folder names get a trailing separator (shown left-to-right, they are file names)
        Dim As String lab = Bidi_Iso(fbNames(i) & IIf(fbIsDir(i), PSEP, ""))
        If Ui_Button("fb.i" & i, r.x + Ui_S(4), ry, r.w - Ui_S(20), rowH - Ui_S(3), lab, IIf(fbSel = i, BTN_SELECTED, BTN_FLAT)) Then
            If fbIsDir(i) Then
                FB_List(Path_Join(fbDir, fbNames(i)))
                Exit For
            ElseIf fbSel = i Then
                fbPick = Path_Join(fbDir, fbNames(i)): Ui_ScrollEnd(): Return 1
            Else
                fbSel = i
            End If
        End If
    Next
    If fbN = 0 Then Ui_TextBlock(r.x + Ui_S(12), y + Ui_S(12), r.w - Ui_S(24), Tr("fb.empty"), FS_BODY, gTheme.textDim)
    Ui_ScrollEnd()
    Dim As Long bw = (r.w - Ui_S(12)) \ 2
    Dim As Long by = r.y + r.h - bh
    If Ui_Button("fb.ok", Ui_MirX(r.x, bw, r.x, r.w), by, bw, bh, Tr("fb.choose"), BTN_PRIMARY, IIf(fbSel >= 0, 1, 0)) Then
        fbPick = Path_Join(fbDir, fbNames(fbSel))
        Return 1
    End If
    If Ui_Button("fb.cancel", Ui_MirX(r.x + bw + Ui_S(12), bw, r.x, r.w), by, bw, bh, Tr("dlg.cancel")) OrElse Ui_KeyPressed(KEY_ESC) Then Return -1
    Return 0
End Function

' ---- engine test ----
Private Sub EngTest_Start(ByRef p As String)
    Eng_Quit(engTest)
    engTestResult = ""
    If Eng_Start(engTest, p) Then
        engTestPhase = 1
        engTestT0 = gNow
    Else
        engTestPhase = 4
        engTestResult = Tr(engTest.errKey) & IIf(engTest.errDetail <> "", " (" & engTest.errDetail & ")", "")
    End If
End Sub

Private Sub EngTest_Tick()
    If engTestPhase = 0 OrElse engTestPhase >= 3 Then Exit Sub
    Eng_Poll(engTest, gNow)
    gUi.anim = 1
    If engTest.state = ENG_FAILED Then
        engTestPhase = 4
        engTestResult = Tr(engTest.errKey) & IIf(engTest.errDetail <> "", " (" & engTest.errDetail & ")", "")
        Eng_Quit(engTest)
        Exit Sub
    End If
    If engTestPhase = 1 AndAlso engTest.state = ENG_READY Then
        Eng_Go(engTest, "r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5Q2/PPPP1PPP/RNB1K1NR w KQkq - 2 3", "", LIM_MOVETIME, 1000)
        engTestT0 = gNow
        engTestPhase = 2
    ElseIf engTestPhase = 2 AndAlso engTest.searchDone Then
        Dim As ChPos p
        Dim As String ek
        Pos_FromFEN(p, engTest.searchFen, ek)
        Dim As ChMove m
        Dim As String bm
        If Mv_FromUCI(p, engTest.bestmove, m) Then bm = Mv_ToSAN(p, m) Else bm = "?? (" & engTest.bestmove & ")"
        Dim As String feats
        If Eng_HasOption(engTest, "MultiPV") Then feats &= "MultiPV "
        If Eng_HasOption(engTest, "UCI_Elo") Then feats &= "UCI_Elo(" & Eng_OptionMin(engTest, "UCI_Elo", 0) & "-" & Eng_OptionMax(engTest, "UCI_Elo", 0) & ") "
        If Eng_HasOption(engTest, "Skill Level") Then feats &= "Skill "
        engTestResult = TrF("eng.test.ok", engTest.name, Nota(bm), Str(engTest.lines(1).depth)) & "  " & TrF("eng.test.features", Nota(Trim(feats)))
        If Not Mv_FromUCI(p, engTest.bestmove, m) Then engTestResult = Tr("eng.err.illegal")
        engTestPhase = 3
        Eng_Quit(engTest)
    End If
End Sub

Sub Engine_Frame()
    EngMgr_Poll(gNow)
    EngTest_Tick()
    If engFoundN < 0 Then engFoundN = EngMgr_FindEngines(engFound())
    If engPathInit = 0 Then engPathEdit = gSet.enginePath: engPathInit = 1
    If fbOpen Then Ui_Block(1)
    Dim As Long top = App_TopBar()
    Dim As Long m = Ui_S(20)
    Dim As Long pw = Ui_S(880)
    If pw > gCv.w - 2 * m Then pw = gCv.w - 2 * m
    Dim As Long px = (gCv.w - pw) \ 2, py = top + m
    Dim As Long ph = gCv.h - top - 2 * m
    Ui_Panel(px, py, pw, ph)
    Dim As Long ix = px + Ui_S(24), iw = pw - Ui_S(48)
    Ui_Label(ix, py + Ui_S(10), iw, Ui_S(40), Tr("eng.title"), FS_TITLE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    Dim As Long bh = Ui_S(40)
    Dim As Long listY = py + Ui_S(58), listH = ph - Ui_S(58) - bh - Ui_S(26)
    Dim As Long rh = Ui_S(38), gap = Ui_S(8)
    Static As Long contentH
    Dim As Long off = Ui_ScrollBegin("engine", px + 2, listY, pw - 4, listH, contentH)
    Dim As Long y = listY - off + Ui_S(6)
    Dim As Long changed = 0
    ' current status
    Dim As String st
    Select Case gEng.state
    Case ENG_OFF: st = Tr("eng.status.off")
    Case ENG_STARTING: st = Tr("eng.starting")
    Case ENG_FAILED: st = Tr(gEng.errKey)
    Case Else: st = TrF("eng.status.inuse", Bidi_Iso(EngMgr_Name()), Tr(IIf(gEngKind = EKIND_BUILTIN, "eng.kind.builtin", "eng.kind.external")))
    End Select
    y += Ui_TextBlock(ix, y, iw, st, FS_BODY, IIf(gEng.state = ENG_FAILED, gTheme.danger, gTheme.text), ALIGN_START, FACE_BOLD) + gap
    If gEngNotice <> "" Then y += Ui_TextBlock(ix, y, iw, gEngNotice, FS_SMALL, gTheme.warn) + gap
    ' engine choice
    If Ui_Choice("eng.mode", ix, y, iw, rh, Tr("eng.mode"), Tr("eng.mode.auto") & "|" & Tr("eng.mode.builtin") & "|" & Tr("eng.mode.external"), gSet.engineMode, Tr("tip.engmode")) Then changed = 1
    y += rh + gap
    y += Ui_TextBlock(ix, y, iw, Tr("eng.mode.help"), FS_SMALL, gTheme.textDim) + gap * 2
    ' external engine path
    Ui_Label(ix, y, iw, Ui_S(26), Tr("eng.path"), FS_BODY, gTheme.text, ALIGN_START, FACE_BOLD)
    y += Ui_S(28)
    Dim As Long brW = Ui_S(150)
    Dim As Long fr = Ui_TextField("eng.pathfield", Ui_MirX(ix, iw - brW - Ui_S(10), ix, iw), y, iw - brW - Ui_S(10), rh, engPathEdit, Tr("eng.path.hint"), 0, 400)
    If fr = 2 Then gSet.enginePath = engPathEdit: changed = 1
    If Ui_Button("eng.browse", Ui_MirX(ix + iw - brW, brW, ix, iw), y, brW, rh, Tr("eng.browse"), BTN_NORMAL, 1, Tr("tip.browse")) Then
        Dim As String startDir = IIf(gSet.enginePath <> "", FB_Parent(gSet.enginePath), Path_Join(App_ResDir(), "engines"))
        If Not Dir_Exists(startDir) Then startDir = App_ResDir()
        FB_List(startDir)
        fbOpen = 1
    End If
    y += rh + gap
    ' detected engines
    If engFoundN > 0 Then
        y += Ui_TextBlock(ix, y, iw, Tr("eng.found"), FS_SMALL, gTheme.textDim) + Ui_S(4)
        For i As Long = 0 To engFoundN - 1
            ' file name on the button (paths of several builds differ only at the end); full path in the tooltip
            Dim As String fnm = Mid(engFound(i), InStrRev(engFound(i), Any "/\") + 1)
            If Ui_Button("eng.f" & i, ix, y, iw, Ui_S(32), Bidi_Iso(fnm), IIf(engFound(i) = gSet.enginePath, BTN_SELECTED, BTN_NORMAL), 1, Tr("tip.usefound") & ": " & engFound(i)) Then
                gSet.enginePath = engFound(i): engPathEdit = engFound(i)
                If gSet.engineMode = 1 Then gSet.engineMode = 0
                changed = 1
            End If
            y += Ui_S(36)
        Next
    Else
        y += Ui_TextBlock(ix, y, iw, Tr("eng.nonefound"), FS_SMALL, gTheme.textDim) + gap
    End If
    y += gap
    ' test
    Dim As Long tw = Ui_S(260)
    Dim As String testPath = IIf(gSet.engineMode = 1, EngMgr_BuiltinPath(), IIf(engPathEdit <> "", engPathEdit, EngMgr_ExternalPath()))
    If gSet.engineMode = 0 AndAlso engPathEdit = "" AndAlso EngMgr_ExternalPath() = "" Then testPath = EngMgr_BuiltinPath()
    If Ui_Button("eng.test", Ui_MirX(ix, tw, ix, iw), y, tw, rh, Tr("eng.test"), BTN_PRIMARY, IIf(engTestPhase = 1 OrElse engTestPhase = 2, 0, 1), Tr("tip.engtest")) Then EngTest_Start(testPath)
    y += rh + gap
    Dim As String tr1
    Select Case engTestPhase
    Case 1: tr1 = Tr("eng.starting")
    Case 2: tr1 = Tr("eng.test.searching")
    Case 3, 4: tr1 = engTestResult
    End Select
    If tr1 <> "" Then y += Ui_TextBlock(ix, y, iw, tr1, FS_BODY, IIf(engTestPhase = 4, gTheme.danger, gTheme.text)) + gap
    ' options
    y += gap
    Ui_Label(ix, y, iw, Ui_S(30), Tr("eng.options"), FS_LARGE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    y += Ui_S(36)
    Dim As Long secs = (gSet.engineMoveMs + 500) \ 1000
    If Ui_Slider("eng.movetime", ix, y, iw, rh, Tr("eng.movetime"), secs, 1, 60, Tr("tip.movetime"), " s") Then gSet.engineMoveMs = secs * 1000: changed = 1
    y += rh + gap
    If Ui_Slider("eng.lines", ix, y, iw, rh, Tr("eng.lines"), gSet.anaLines, 1, 5, Tr("tip.analines")) Then changed = 1: gPlay.anaConfigured = 0
    y += rh + gap
    Dim As Long thr = gSet.engineThreads
    If Ui_Slider("eng.threads", ix, y, iw, rh, Tr("eng.threads"), thr, 1, 16, Tr("tip.threads")) Then gSet.engineThreads = thr: changed = 2
    y += rh + gap
    Dim As Long hsh = gSet.engineHashMB
    If Ui_Slider("eng.hash", ix, y, iw, rh, Tr("eng.hash"), hsh, 8, 1024, Tr("tip.hash"), " MB") Then gSet.engineHashMB = hsh: changed = 2
    y += rh + gap
    y += Ui_TextBlock(ix, y, iw, Tr("eng.about"), FS_SMALL, gTheme.textDim) + gap
    contentH = y + off - listY + Ui_S(20)
    Ui_ScrollEnd()
    Static As Long pendingRestart
    If changed Then
        App_SaveSettings()
        If changed = 1 AndAlso gIn.mDown = 0 Then EngMgr_Restart() Else pendingRestart = 1
    End If
    If pendingRestart AndAlso gIn.mDown = 0 Then EngMgr_Restart(): pendingRestart = 0
    Dim As Long bw = Ui_S(220)
    If Ui_Button("eng.back", Ui_MirX(ix + iw - bw, bw, ix, iw), py + ph - bh - Ui_S(14), bw, bh, Tr("dlg.back"), BTN_PRIMARY) OrElse (Ui_KeyPressed(KEY_ESC) AndAlso CBool(fbOpen = 0)) Then
        If engPathEdit <> gSet.enginePath Then gSet.enginePath = engPathEdit: App_SaveSettings(): EngMgr_Restart()
        Eng_Quit(engTest): engTestPhase = 0
        engFoundN = -1
        App_Go(IIf(gPrevScreen = SCR_ENGINE, SCR_MENU, gPrevScreen))
    End If
    Ui_Block(0)
    If fbOpen Then
        Dim As Long r = FB_Dialog()
        If r = 1 Then
            gSet.enginePath = fbPick: engPathEdit = fbPick
            If gSet.engineMode = 1 Then gSet.engineMode = 2
            App_SaveSettings()
            EngMgr_Restart()
            EngTest_Start(fbPick)
        End If
        If r <> 0 Then fbOpen = 0
    End If
End Sub
