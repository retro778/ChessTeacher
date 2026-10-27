' scr_setup.bas - position setup with validation (included by chessteacher.bas)

Dim Shared As ChPos setupPos
Dim Shared As BoardView setupBv
Dim Shared As Long setupPiece = 6       ' white king; 0 = eraser
Dim Shared As Long setupInit
Dim Shared As String setupFen, setupFenShown

Sub Setup_FromPos(ByRef p As ChPos)
    If setupInit = 0 Then Bv_Init(setupBv)
    setupPos = p
    setupInit = 1
    setupFenShown = ""
End Sub

' castling rights that the current piece placement allows
Private Function Setup_PossibleCastle(ByRef p As ChPos) As Long
    Dim As Long m = 0
    If p.sq(4) = MakePiece(0, PC_KING) Then
        If p.sq(7) = MakePiece(0, PC_ROOK) Then m Or= CASTLE_WK
        If p.sq(0) = MakePiece(0, PC_ROOK) Then m Or= CASTLE_WQ
    End If
    If p.sq(60) = MakePiece(1, PC_KING) Then
        If p.sq(63) = MakePiece(1, PC_ROOK) Then m Or= CASTLE_BK
        If p.sq(56) = MakePiece(1, PC_ROOK) Then m Or= CASTLE_BQ
    End If
    Return m
End Function

Sub Setup_Frame()
    If setupInit = 0 Then
        Pos_SetStart(setupPos)
        Bv_Init(setupBv)
        setupInit = 1
    End If
    setupBv.interactive = 0
    Dim As Long top = App_TopBar()
    Dim As Long m = Ui_S(16)
    Dim As Long availH = gCv.h - top - 2 * m - Ui_S(12)
    Dim As Long bs = availH
    If bs > gCv.w * 58 \ 100 Then bs = gCv.w * 58 \ 100
    bs = ((bs - Ui_S(12)) \ 8) * 8
    Dim As Long bxL = m + Ui_S(6)
    setupBv.x = Ui_MirX(bxL, bs, 0, gCv.w)
    setupBv.y = top + m + Ui_S(6)
    setupBv.size = bs
    setupBv.showCoords = 1
    setupBv.showLast = 0
    ' editing by clicking squares
    Dim As Long csq = Bv_ClickedSquare(setupBv)
    If csq >= 0 Then
        gUi.mouseUsed = 1
        If setupPiece = 0 OrElse setupPos.sq(csq) = setupPiece Then
            setupPos.sq(csq) = 0
        Else
            ' only one king per colour: placing a king moves it
            If PieceType(setupPiece) = PC_KING Then
                For s As Long = 0 To 63
                    If setupPos.sq(s) = setupPiece Then setupPos.sq(s) = 0
                Next
            End If
            setupPos.sq(csq) = setupPiece
        End If
        setupPos.ep = -1
        Audio_Play(SND_CLICK)
    End If
    If CBool(gIn.rPressed <> 0) AndAlso Ui_Hover(setupBv.x, setupBv.y, bs, bs) Then
        Dim As Long rs = Bv_SquareAt(setupBv, gIn.mx, gIn.my)
        If rs >= 0 Then setupPos.sq(rs) = 0: setupPos.ep = -1
    End If
    setupPos.castle = setupPos.castle And Setup_PossibleCastle(setupPos)
    ' kings for the validator
    setupPos.kingSq(0) = -1: setupPos.kingSq(1) = -1
    For s As Long = 0 To 63
        If PieceType(setupPos.sq(s)) = PC_KING Then setupPos.kingSq(PieceColor(setupPos.sq(s))) = s
    Next
    Dim As String errKey
    Dim As Long valid = 0
    If setupPos.kingSq(0) >= 0 AndAlso setupPos.kingSq(1) >= 0 Then
        valid = IIf(Pos_Validate(setupPos, errKey), 1, 0)
    Else
        errKey = "fen.err.kings"
    End If
    Dim As ChMove dummy
    setupBv.editMode = 1
    Bv_ClearMarks(setupBv)
    Bv_Frame(setupBv, setupPos, dummy, gNow)

    ' panel
    Dim As Long pxL = bxL + bs + Ui_S(28)
    Dim As Long pw = gCv.w - pxL - m
    Dim As Long px = Ui_MirX(pxL, pw, 0, gCv.w), py = top + m
    Dim As Long ph = gCv.h - top - 2 * m
    Ui_Panel(px, py, pw, ph)
    Dim As Long ix = px + Ui_S(16), iw = pw - Ui_S(32)
    Dim As Long y = py + Ui_S(12)
    Ui_Label(ix, y, iw, Ui_S(36), Tr("setup.title"), FS_LARGE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    y += Ui_S(38)
    ' the controls scroll when they do not fit (large scale, small window)
    Dim As Long scTop = y, scBottom = py + ph - Ui_S(14) - 2 * Ui_S(38) - Ui_S(8) - Ui_S(8)
    Static As Long scContent
    Dim As Long scOff = Ui_ScrollBegin("setup.panel", px + 2, scTop, pw - 4, scBottom - scTop, scContent)
    y -= scOff
    Dim As Long hh = Ui_TextBlock(ix, y, iw, Tr("setup.help"), FS_SMALL, gTheme.textDim)
    y += hh + Ui_S(10)
    ' palette: 2 rows of 6 pieces, plus eraser
    Dim As Long cell = (iw - Ui_S(6) * 6) \ 7
    If cell > Ui_S(56) Then cell = Ui_S(56)
    For c As Long = 0 To 1
        For t As Long = 0 To 5
            Dim As Long pc = MakePiece(c, PC_KING - t)
            Dim As Long cxL = ix + t * (cell + Ui_S(6))
            Dim As Long cx = Ui_MirX(cxL, cell, ix, iw)
            Dim As Long cy = y + c * (cell + Ui_S(6))
            Dim As Long hov = IIf(Ui_Hover(cx, cy, cell, cell), 1, 0)
            Cv_FillRoundRect(gCv, cx, cy, cell, cell, Ui_S(6), IIf(setupPiece = pc, gTheme.accent, IIf(hov, gTheme.buttonHover, gTheme.button)))
            Piece_Draw(gCv, pc, cx + Ui_S(3), cy + Ui_S(3), cell - Ui_S(6))
            If hov Then
                gUi.cursor = CURSOR_HAND
                If gIn.mPressed Then setupPiece = pc
            End If
        Next
    Next
    ' eraser
    Dim As Long exL = ix + 6 * (cell + Ui_S(6))
    Dim As Long ex = Ui_MirX(exL, cell, ix, iw)
    If Ui_Button("setup.eraser", ex, y, cell, cell * 2 + Ui_S(6), "X", IIf(setupPiece = 0, BTN_SELECTED, BTN_NORMAL), 1, Tr("tip.eraser")) Then setupPiece = 0
    y += cell * 2 + Ui_S(18)
    ' side to move
    Dim As Long rh = Ui_S(38)
    Dim As Long sideIdx = setupPos.side
    If Ui_Choice("setup.side", ix, y, iw, rh, Tr("setup.side"), Tr("side.white") & "|" & Tr("side.black"), sideIdx) Then setupPos.side = sideIdx: setupPos.ep = -1
    y += rh + Ui_S(8)
    ' castling
    Ui_Label(ix, y, iw, Ui_S(26), Tr("setup.castling"), FS_BODY, gTheme.text, ALIGN_START, FACE_BOLD)
    y += Ui_S(28)
    Dim As Long poss = Setup_PossibleCastle(setupPos)
    Dim As String cl(0 To 3) = {Tr("setup.wk"), Tr("setup.wq"), Tr("setup.bk"), Tr("setup.bq")}
    Dim As Long bits(0 To 3) = {CASTLE_WK, CASTLE_WQ, CASTLE_BK, CASTLE_BQ}
    Dim As Long hw = (iw - Ui_S(10)) \ 2
    For i As Long = 0 To 3
        Dim As Long v = IIf(setupPos.castle And bits(i), 1, 0)
        Dim As Long cxL = ix + (i Mod 2) * (hw + Ui_S(10))
        If poss And bits(i) Then
            If Ui_Check("setup.c" & i, Ui_MirX(cxL, hw, ix, iw), y + (i \ 2) * Ui_S(32), hw, Ui_S(30), cl(i), v, Tr("tip.castlingright")) Then
                If v Then setupPos.castle Or= bits(i) Else setupPos.castle And= Not bits(i)
            End If
        Else
            Ui_Label(Ui_MirX(cxL, hw, ix, iw), y + (i \ 2) * Ui_S(32), hw, Ui_S(30), "-  " & cl(i), FS_SMALL, gTheme.textDim)
        End If
    Next
    y += Ui_S(70)
    ' FEN field (edit and press Enter to apply)
    Dim As String curFen = Pos_ToFEN(setupPos)
    If gUi.focus <> "setup.fen" Then setupFenShown = curFen
    Ui_Label(ix, y, iw, Ui_S(24), Tr("setup.fen"), FS_SMALL, gTheme.textDim)
    y += Ui_S(24)
    Dim As Long fr = Ui_TextField("setup.fen", ix, y, iw, Ui_S(38), setupFenShown, "FEN", 0, 120)
    If fr = 2 Then
        Dim As ChPos np
        Dim As String ek
        If Pos_FromFEN(np, setupFenShown, ek) Then
            setupPos = np
            Ui_SetFocus("")
            Ui_Toast(Tr("setup.fenapplied"), TOAST_GOOD)
        Else
            Ui_Toast(Tr("err.fen") & " " & Tr(ek), TOAST_BAD)
        End If
    End If
    y += Ui_S(46)
    ' validation result (text + symbol, not colour alone)
    Dim As String vt
    If valid Then
        vt = Utf8_Encode(&h2714) & " " & Tr("setup.valid")
    Else
        vt = Utf8_Encode(&h2716) & " " & Tr(errKey)
    End If
    Dim As Long vh = Ui_TextBlock(ix, y, iw, vt, FS_BODY, IIf(valid, gTheme.good, gTheme.danger), ALIGN_START, FACE_BOLD)
    y += vh + Ui_S(10)
    scContent = y + scOff - scTop
    Ui_ScrollEnd()
    ' buttons
    Dim As Long bh = Ui_S(38), bgap = Ui_S(8)
    Dim As Long cw = (iw - 2 * bgap) \ 3
    Dim As Long by = py + ph - Ui_S(14) - 2 * bh - bgap
    If Ui_Button("setup.start", Ui_MirX(ix, cw, ix, iw), by, cw, bh, Tr("setup.startpos"), BTN_NORMAL, 1, Tr("tip.startpos")) Then Pos_SetStart(setupPos)
    If Ui_Button("setup.clear", Ui_MirX(ix + cw + bgap, cw, ix, iw), by, cw, bh, Tr("setup.clear"), BTN_NORMAL, 1, Tr("tip.clearboard")) Then
        Dim As Long sd = setupPos.side
        Pos_Clear(setupPos)
        setupPos.side = sd
    End If
    If Ui_Button("setup.flip", Ui_MirX(ix + 2 * (cw + bgap), cw, ix, iw), by, cw, bh, Tr("play.flip"), BTN_NORMAL, 1, Tr("tip.flip")) Then setupBv.flipped = 1 - setupBv.flipped
    by += bh + bgap
    If Ui_Button("setup.play", Ui_MirX(ix, cw, ix, iw), by, cw, bh, Tr("setup.play"), BTN_PRIMARY, valid, Tr("tip.setupplay")) Then
        Play_StartNew(PM_LOCAL, Pos_ToFEN(setupPos))
        gPlay.bv.flipped = setupBv.flipped
        App_Go(SCR_PLAY)
    End If
    If Ui_Button("setup.analyze", Ui_MirX(ix + cw + bgap, cw, ix, iw), by, cw, bh, Tr("setup.analyze"), BTN_PRIMARY, valid, Tr("tip.setupanalyze")) Then
        Play_StartNew(PM_ANALYSIS, Pos_ToFEN(setupPos))
        gPlay.bv.flipped = setupBv.flipped
        App_Go(SCR_PLAY)
    End If
    If Ui_Button("setup.back", Ui_MirX(ix + 2 * (cw + bgap), cw, ix, iw), by, cw, bh, Tr("dlg.back"), BTN_NORMAL) OrElse (Ui_KeyPressed(KEY_ESC) AndAlso CBool(gUi.focus <> "setup.fen")) Then
        App_Go(IIf(gPrevScreen = SCR_SETUP, SCR_MENU, gPrevScreen))
    End If
End Sub
