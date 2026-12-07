' scr_menu.bas - main menu (included by chessteacher.bas)

Dim Shared As BoardView menuBv
Dim Shared As ChPos menuPos
Dim Shared As Long menuInit
Dim Shared As Long menuHasAutosave = -1

Declare Sub Play_StartNew(ByVal mode As Long, ByRef fen As String)
Declare Function Play_Resume() As Boolean
Declare Sub NewGame_Open(ByVal mode As Long)
Declare Function NewGame_Dialog() As Long
Dim Shared As Long menuNewDlg

Sub Menu_Frame()
    If menuInit = 0 Then
        Bv_Init(menuBv)
        menuBv.interactive = 0
        Dim As String e
        ' a quiet decorative position: the Italian Game
        Pos_FromFEN(menuPos, "r1bqk1nr/pppp1ppp/2n5/2b1p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4", e)
        menuInit = 1
    End If
    If menuNewDlg Then Ui_Block(1)
    If menuHasAutosave < 0 OrElse gPlay.active <> 0 Then menuHasAutosave = IIf(CBool(gPlay.active <> 0) OrElse Autosave_Exists(), 1, 0)
    Dim As Long top = App_TopBar()
    Dim As Long m = Ui_S(28)
    Dim As Long availH = gCv.h - top - 2 * m
    ' left column (start side): menu; other side: decorative board + welcome
    Dim As Long colW = Ui_S(430)
    If colW > gCv.w * 45 \ 100 Then colW = gCv.w * 45 \ 100
    Dim As Long px = Ui_MirX(m, colW, 0, gCv.w), py = top + m
    Ui_Panel(px, py, colW, availH)
    Dim As Long ix = px + Ui_S(24), iw = colW - Ui_S(48)
    Dim As Long y = py + Ui_S(20)
    Ui_Label(ix, y, iw, Ui_S(44), Tr("menu.heading"), FS_TITLE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    y += Ui_S(48)
    Dim As Long th = Ui_TextBlock(ix, y, iw, Tr("menu.subtitle"), FS_BODY, gTheme.textDim)
    y += th + Ui_S(18)
    ' button height adapts to the window: all buttons and the status text must fit
    Dim As String vtxt = TrF("menu.version", APP_VERSION)
    Dim As Long vh = Ui_TextHeight(vtxt, FS_SMALL, iw)
    Dim As Long nBtn = 12 + IIf(menuHasAutosave, 1, 0)
    Dim As Long gap = Ui_S(8)
    Dim As Long bh = (py + availH - Ui_S(20) - vh - Ui_S(12) - y) \ nBtn - gap
    If bh > Ui_S(46) Then bh = Ui_S(46)
    ' large UI scales in small windows: the buttons scroll instead of leaving the window
    Static As Long menuContentH
    ' the status text is dropped first; the list scrolls only when the buttons alone do not fit
    Dim As Long bhNoText = (py + availH - Ui_S(20) - y) \ nBtn - gap
    If bh < Ui_S(30) AndAlso bhNoText >= Ui_S(30) Then bh = Ui_S(30)
    Dim As Long menuScroll = IIf(bh < Ui_S(30), 1, 0), mTop = y, mOff = 0
    If menuScroll Then
        bh = Ui_S(32)
        mOff = Ui_ScrollBegin("menu.btns", px + 2, mTop, colW - 4, py + availH - Ui_S(10) - mTop, menuContentH)
        y -= mOff
    End If
    If menuHasAutosave Then
        If Ui_Button("menu.continue", ix, y, iw, bh, Tr("menu.continue"), BTN_PRIMARY, 1, Tr("tip.continue")) Then
            If CBool(gPlay.active <> 0) OrElse Play_Resume() Then App_Go(SCR_PLAY) Else Ui_Toast(Tr("err.resume"), TOAST_BAD)
        End If
        y += bh + gap
    End If
    If Ui_Button("menu.today", ix, y, iw, bh, Tr("menu.today"), IIf(menuHasAutosave, BTN_NORMAL, BTN_PRIMARY), 1, Tr("tip.today")) Then App_Go(SCR_TODAY)
    y += bh + gap
    If Ui_Button("menu.learn", ix, y, iw, bh, Tr("menu.learn"), BTN_NORMAL, 1, Tr("tip.learn")) Then App_Go(SCR_COURSE)
    y += bh + gap
    If Ui_Button("menu.engine", ix, y, iw, bh, Tr("menu.engine"), BTN_NORMAL, 1, Tr("tip.engine")) Then
        NewGame_Open(PM_ENGINE)
        menuNewDlg = 1
    End If
    y += bh + gap
    If Ui_Button("menu.local", ix, y, iw, bh, Tr("menu.local"), BTN_NORMAL, 1, Tr("tip.local")) Then
        Play_StartNew(PM_LOCAL, "")
        App_Go(SCR_PLAY)
    End If
    y += bh + gap
    ' online play: back to a running online game, or into the lobby
    Dim As Long olGame = IIf(Online_Game()->active AndAlso Online_Game()->status = "active", 1, 0)
    If Ui_Button("menu.online", ix, y, iw, bh, Tr(IIf(olGame, "menu.onlinegame", "menu.online")), IIf(olGame, BTN_PRIMARY, BTN_NORMAL), 1, Tr("tip.online")) Then
        If olGame Then App_Go(SCR_ONLINEGAME) Else Online_Enter()
    End If
    y += bh + gap
    If Ui_Button("menu.analysis", ix, y, iw, bh, Tr("menu.analysis"), BTN_NORMAL, 1, Tr("tip.analysis")) Then
        Play_StartNew(PM_ANALYSIS, "")
        App_Go(SCR_PLAY)
    End If
    y += bh + gap
    If Ui_Button("menu.setup", ix, y, iw, bh, Tr("menu.setup"), BTN_NORMAL, 1, Tr("tip.setup")) Then
        App_Go(SCR_SETUP)
    End If
    y += bh + gap
    If Ui_Button("menu.tourney", ix, y, iw, bh, Tr("menu.tourney"), BTN_NORMAL, 1, Tr("tip.tourney")) Then App_Go(SCR_TOURNEYS)
    y += bh + gap
    If Ui_Button("menu.progress", ix, y, iw, bh, Tr("menu.progress"), BTN_NORMAL, 1, Tr("tip.progress")) Then App_Go(SCR_PROGRESS)
    y += bh + gap
    If Ui_Button("menu.settings", ix, y, iw, bh, Tr("menu.settings"), BTN_NORMAL, 1, Tr("tip.settings")) Then App_Go(SCR_SETTINGS)
    y += bh + gap
    If Ui_Button("menu.help", ix, y, iw, bh, Tr("menu.help"), BTN_NORMAL, 1, Tr("tip.help")) Then App_Go(SCR_HELP)
    y += bh + gap
    If Ui_Button("menu.quit", ix, y, iw, bh, Tr("menu.quit"), BTN_DANGER, 1) Then gQuitReq = 1
    y += bh + gap
    ' honest status of the program
    If menuScroll Then
        y += Ui_TextBlock(ix, y, iw, vtxt, FS_SMALL, gTheme.textDim) + Ui_S(10)
        menuContentH = y + mOff - mTop
        Ui_ScrollEnd()
    Else
        Dim As Long vy = py + availH - vh - Ui_S(16)
        If vy > y Then Ui_TextBlock(ix, vy, iw, vtxt, FS_SMALL, gTheme.textDim)
    End If

    ' decorative board and welcome text on the other side
    Dim As Long ox = m * 2 + colW, ow = gCv.w - ox - m
    If ow > Ui_S(260) Then
        Dim As Long bs = availH - Ui_S(150)
        If bs > ow - Ui_S(40) Then bs = ow - Ui_S(40)
        bs = (bs \ 8) * 8
        Dim As Long bxL = ox + (ow - bs) \ 2
        menuBv.x = Ui_MirX(bxL, bs, 0, gCv.w)
        menuBv.y = py + Ui_S(20)
        menuBv.size = bs
        menuBv.showCoords = gSet.showCoords
        Bv_ClearMarks(menuBv)
        If gSet.showArrows Then
            Bv_AddArrow(menuBv, Sq_Parse("c4"), Sq_Parse("f7"), &hB0E0533A)
            Bv_AddArrow(menuBv, Sq_Parse("f3"), Sq_Parse("g5"), &hA04C9AD9)
        End If
        Dim As ChMove dummy
        Bv_Frame(menuBv, menuPos, dummy, gNow)
        Dim As Long ty = menuBv.y + bs + Ui_S(18)
        Ui_TextBlock(Ui_MirX(bxL, bs, 0, gCv.w), ty, bs, Tr("menu.boardcaption"), FS_BODY, gTheme.textDim, ALIGN_CENTER)
    End If
    If Ui_KeyPressed(KEY_ESC) AndAlso menuNewDlg = 0 Then gQuitReq = 1
    Ui_Block(0)
    If menuNewDlg Then
        Dim As Long r = NewGame_Dialog()
        If r = 1 Then App_Go(SCR_PLAY)
        If r <> 0 Then menuNewDlg = 0
    End If
End Sub
