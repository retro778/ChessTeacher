' scr_help.bas - built-in user guide and licence information (included by chessteacher.bas)

Sub Help_Frame()
    Dim As Long top = App_TopBar()
    Dim As Long m = Ui_S(20)
    Dim As Long pw = Ui_S(900)
    If pw > gCv.w - 2 * m Then pw = gCv.w - 2 * m
    Dim As Long px = (gCv.w - pw) \ 2, py = top + m
    Dim As Long ph = gCv.h - top - 2 * m
    Ui_Panel(px, py, pw, ph)
    Dim As Long ix = px + Ui_S(28), iw = pw - Ui_S(56)
    Dim As Long bh = Ui_S(40)
    Dim As Long listY = py + Ui_S(14), listH = ph - bh - Ui_S(40)
    Static As Long contentH
    Dim As Long off = Ui_ScrollBegin("help", px + 2, listY, pw - 4, listH, contentH)
    Dim As Long y = listY - off + Ui_S(6)
    Dim As String secs(0 To 13) = {"help.s1", "help.s10", "help.s11", "help.s12", "help.s13", "help.s14", "help.s2", "help.s9", "help.s3", "help.s4", "help.s5", "help.s6", "help.s7", "help.s8"}
    For i As Long = 0 To 13
        Dim As String t = Tr(secs(i) & ".title")
        If t = secs(i) & ".title" Then Continue For
        Ui_Label(ix, y, iw, Ui_S(36), t, FS_LARGE, gTheme.titleText, ALIGN_START, FACE_BOLD)
        y += Ui_S(40)
        y += Ui_TextBlock(ix, y, iw, Tr(secs(i) & ".body"), FS_BODY, gTheme.text) + Ui_S(16)
    Next
    y += Ui_TextBlock(ix, y, iw, TrF("help.datadir", Nota(App_DataDir())), FS_SMALL, gTheme.textDim) + Ui_S(10)
    contentH = y + off - listY + Ui_S(10)
    Ui_ScrollEnd()
    Dim As Long bw = Ui_S(220)
    If Ui_Button("help.back", Ui_MirX(ix + iw - bw, bw, ix, iw), py + ph - bh - Ui_S(14), bw, bh, Tr("dlg.back"), BTN_PRIMARY) OrElse Ui_KeyPressed(KEY_ESC) Then
        App_Go(SCR_MENU)
    End If
End Sub
