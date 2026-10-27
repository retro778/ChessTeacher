' scr_settings.bas - preferences screen (included by chessteacher.bas)

Dim Shared As Long setWinPreset = -1

Private Sub Settings_Heading(ByVal x As Long, ByRef y As Long, ByVal w As Long, ByRef txt As String)
    y += Ui_S(10)
    Ui_Label(x, y, w, Ui_S(32), txt, FS_LARGE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    y += Ui_S(34)
    Cv_FillRect(gCv, x, y, w, 1, gTheme.border)
    y += Ui_S(10)
End Sub

Sub Settings_Frame()
    Dim As Long top = App_TopBar()
    Dim As Long m = Ui_S(20)
    Dim As Long pw = Ui_S(820)
    If pw > gCv.w - 2 * m Then pw = gCv.w - 2 * m
    Dim As Long px = (gCv.w - pw) \ 2, py = top + m
    Dim As Long ph = gCv.h - top - 2 * m
    Ui_Panel(px, py, pw, ph)
    Dim As Long ix = px + Ui_S(24), iw = pw - Ui_S(48)
    Ui_Label(ix, py + Ui_S(10), iw, Ui_S(40), Tr("set.title"), FS_TITLE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    Dim As Long bh = Ui_S(40)
    Dim As Long listY = py + Ui_S(58), listH = ph - Ui_S(58) - bh - Ui_S(26)
    Dim As Long rh = Ui_S(38), gap = Ui_S(8)
    Static As Long contentH
    Dim As Long off = Ui_ScrollBegin("settings", px + 2, listY, pw - 4, listH, contentH)
    Dim As Long y = listY - off
    Dim As Long changed = 0, themeChanged = 0, audioChanged = 0

    Settings_Heading(ix, y, iw, Tr("set.sec.language"))
    Dim As Long li = gSet.lang
    If Ui_Choice("set.lang", ix, y, iw, rh, Tr("set.language"), "English|" & TrL("lang.selfname", LANG_HE), li, Tr("tip.language")) Then App_SetLang(li)
    y += rh + gap

    Settings_Heading(ix, y, iw, Tr("set.sec.appearance"))
    If Ui_Choice("set.style", ix, y, iw, rh, Tr("set.style"), Tr("style.classical") & "|" & Tr("style.romantic") & "|" & Tr("style.modern"), gSet.style, Tr("tip.style")) Then themeChanged = 1
    y += rh + gap
    If Ui_Choice("set.theme", ix, y, iw, rh, Tr("set.theme"), Tr("theme.light") & "|" & Tr("theme.dark"), gSet.theme) Then themeChanged = 1
    y += rh + gap
    Dim As String pals
    For i As Long = 0 To BOARD_PALETTES - 1
        pals &= IIf(i > 0, "|", "") & Tr(Theme_PaletteName(i))
    Next
    If Ui_Choice("set.board", ix, y, iw, rh, Tr("set.board"), pals, gSet.boardPal) Then themeChanged = 1
    y += rh + gap
    Dim As String sets
    For i As Long = 0 To PIECE_SETS - 1
        sets &= IIf(i > 0, "|", "") & Tr(Pieces_SetName(i))
    Next
    If Ui_Choice("set.pieces", ix, y, iw, rh, Tr("set.pieces"), sets, gSet.pieceSet) Then themeChanged = 1
    y += rh + gap
    ' preview of board colours and pieces
    Dim As Long pvs = Ui_S(40)
    Dim As Long pvT(0 To 5) = {PC_KING, PC_QUEEN, PC_KNIGHT, PC_KING, PC_ROOK, PC_PAWN}
    For i As Long = 0 To 5
        Dim As Long pxL = ix + i * pvs
        Dim As Long sx = Ui_MirX(pxL, pvs, ix, iw)
        Cv_FillRect(gCv, sx, y, pvs, pvs, IIf(i Mod 2, gBoardPal.dark, gBoardPal.light))
        Piece_Draw(gCv, MakePiece(IIf(i < 3, 0, 1), pvT(i)), sx, y, pvs)
    Next
    y += pvs + gap * 2
    If Ui_Slider("set.uiscale", ix, y, iw, rh, Tr("set.uiscale"), gSet.uiScale, 70, 160, Tr("tip.uiscale"), "%") Then changed = 1
    y += rh + gap
    If Ui_Slider("set.textscale", ix, y, iw, rh, Tr("set.textscale"), gSet.textScale, 80, 150, Tr("tip.textscale"), "%") Then changed = 1
    y += rh + gap

    Settings_Heading(ix, y, iw, Tr("set.sec.board"))
    If Ui_Check("set.coords", ix, y, iw, rh, Tr("set.coords"), gSet.showCoords) Then changed = 1
    y += rh
    If Ui_Check("set.last", ix, y, iw, rh, Tr("set.lastmove"), gSet.showLast) Then changed = 1
    y += rh
    If Ui_Check("set.legal", ix, y, iw, rh, Tr("set.legal"), gSet.showLegal, Tr("tip.legal")) Then changed = 1
    y += rh
    If Ui_Check("set.arrows", ix, y, iw, rh, Tr("set.arrows"), gSet.showArrows, Tr("tip.arrows")) Then changed = 1
    y += rh
    If Ui_Check("set.anim", ix, y, iw, rh, Tr("set.animate"), gSet.animate) Then changed = 1
    y += rh
    If Ui_Check("set.autoqueen", ix, y, iw, rh, Tr("set.autoqueen"), gSet.autoQueen, Tr("tip.autoqueen")) Then changed = 1
    y += rh
    If Ui_Check("set.figurines", ix, y, iw, rh, Tr("set.figurines"), gSet.figurines, Tr("tip.figurines")) Then changed = 1
    y += rh + gap

    Settings_Heading(ix, y, iw, Tr("set.sec.window"))
    Dim As Long fsv = gSet.fullscreen
    If Ui_Check("set.fullscreen", ix, y, iw, rh, Tr("set.fullscreen"), fsv, Tr("tip.fullscreen")) Then
        gSet.fullscreen = fsv
        Plat_SetFullscreen(fsv)
        changed = 1
    End If
    y += rh + gap
    Dim As Long pw0(0 To 4) = {1024, 1280, 1366, 1600, 1920}, ph0(0 To 4) = {700, 760, 768, 900, 1080}
    If setWinPreset < 0 Then
        setWinPreset = 1
        For i As Long = 0 To 4
            If gSet.winW = pw0(i) AndAlso gSet.winH = ph0(i) Then setWinPreset = i
        Next
    End If
    Dim As Long bwApply = Ui_S(150)
    Ui_Choice("set.winsize", ix, y, iw - bwApply - Ui_S(10), rh, Tr("set.winsize"), "1024 x 700|1280 x 760|1366 x 768|1600 x 900|1920 x 1080", setWinPreset, Tr("tip.winsize"))
    If Ui_Button("set.winapply", Ui_MirX(ix + iw - bwApply, bwApply, ix, iw), y, bwApply, rh, Tr("set.apply")) Then
        gSet.winW = pw0(setWinPreset): gSet.winH = ph0(setWinPreset)
        gSet.fullscreen = 0
        Plat_SetWindowSize(gSet.winW, gSet.winH)
        changed = 1
    End If
    y += rh + gap
    Ui_TextBlock(ix, y, iw, Tr("set.windowhint"), FS_SMALL, gTheme.textDim)
    y += Ui_TextHeight(Tr("set.windowhint"), FS_SMALL, iw) + gap

    Settings_Heading(ix, y, iw, Tr("set.sec.sound"))
    Ui_TextBlock(ix, y, iw, Tr(Audio_StatusKey()), FS_SMALL, IIf(Audio_Available(), gTheme.textDim, gTheme.warn))
    y += Ui_TextHeight(Tr(Audio_StatusKey()), FS_SMALL, iw) + gap
    If Ui_Check("set.sound", ix, y, iw, rh, Tr("set.sound"), gSet.soundOn) Then audioChanged = 1
    y += rh
    If Ui_Slider("set.soundvol", ix, y, iw, rh, Tr("set.soundvol"), gSet.soundVol, 0, 100, "", "%") Then audioChanged = 1
    y += rh + gap
    If Ui_Check("set.music", ix, y, iw, rh, Tr("set.music"), gSet.musicOn, Tr("tip.music")) Then audioChanged = 1
    y += rh
    If Ui_Slider("set.musicvol", ix, y, iw, rh, Tr("set.musicvol"), gSet.musicVol, 0, 100, "", "%") Then audioChanged = 1
    y += rh + gap
    If Ui_Button("set.testsound", Ui_MirX(ix, Ui_S(220), ix, iw), y, Ui_S(220), rh, Tr("set.testsound"), BTN_NORMAL, IIf(Audio_Available(), 1, 0)) Then Audio_Play(SND_SUCCESS)
    y += rh + gap

    Settings_Heading(ix, y, iw, Tr("set.sec.engine"))
    y += Ui_TextBlock(ix, y, iw, TrF("set.engine.current", Bidi_Iso(EngMgr_Name())), FS_SMALL, gTheme.textDim) + gap
    If Ui_Button("set.engine", Ui_MirX(ix, Ui_S(260), ix, iw), y, Ui_S(260), rh, Tr("set.engine"), BTN_NORMAL, 1, Tr("tip.enginescreen")) Then App_Go(SCR_ENGINE)
    y += rh + gap
    Settings_Heading(ix, y, iw, Tr("set.sec.ai"))
    y += Ui_TextBlock(ix, y, iw, IIf(gSet.ai.enabled, TrF("set.ai.on", Tr("ai.p." & Ai_ProviderId(gSet.ai.provider))), Tr("set.ai.off")), FS_SMALL, gTheme.textDim) + gap
    If Ui_Button("set.ai", Ui_MirX(ix, Ui_S(260), ix, iw), y, Ui_S(260), rh, Tr("set.ai"), BTN_NORMAL, 1, Tr("tip.aiscreen")) Then App_Go(SCR_AISET)
    y += rh + gap

    Settings_Heading(ix, y, iw, Tr("set.sec.data"))
    Dim As String dt = TrF("set.datadir", Nota(App_DataDir()))
    y += Ui_TextBlock(ix, y, iw, dt, FS_SMALL, gTheme.textDim) + gap
    contentH = y + off - listY + Ui_S(20)
    Ui_ScrollEnd()

    If themeChanged Then
        Theme_Apply(gSet.style, gSet.theme, gSet.boardPal)
        Txt_SetAccent(gTheme.notation)
        Pieces_SetSet(gSet.pieceSet)
        changed = 1
    End If
    If audioChanged Then
        Audio_Apply(gSet.soundOn, gSet.soundVol, gSet.musicOn, gSet.musicVol)
        changed = 1
    End If
    ' save when the mouse is released after a change (sliders change continuously)
    Static As Long pending
    If changed Then pending = 1
    If pending AndAlso gIn.mDown = 0 Then App_SaveSettings(): pending = 0
    Dim As Long bw = Ui_S(220)
    Dim As Long by = py + ph - bh - Ui_S(14)
    If Ui_Button("set.reset", Ui_MirX(ix, bw, ix, iw), by, bw, bh, Tr("set.reset"), BTN_NORMAL, 1, Tr("tip.reset")) Then
        Dim As Long keepLang = gSet.lang
        Dim As String keepEngine = gSet.enginePath
        Settings_Defaults(gSet)
        gSet.lang = keepLang
        gSet.enginePath = keepEngine
        App_ApplySettings()
        App_SaveSettings()
        setWinPreset = -1
    End If
    If Ui_Button("set.back", Ui_MirX(ix + iw - bw, bw, ix, iw), by, bw, bh, Tr("dlg.back"), BTN_PRIMARY) OrElse Ui_KeyPressed(KEY_ESC) Then
        App_SaveSettings()
        App_Go(IIf(gPrevScreen = SCR_SETTINGS, SCR_MENU, gPrevScreen))
    End If
End Sub
