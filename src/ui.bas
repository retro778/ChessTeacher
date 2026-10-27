' ui.bas - immediate-mode widget toolkit
#include once "ui.bi"
#include once "theme.bi"
#include once "bidi.bi"

Dim Shared gUi As UiState

' keyboard focus order of the previous and the current frame
Dim Shared As String focPrev(Any), focCur(Any)
Dim Shared As Long focPrevN, focCurN
Dim Shared As Long tabDir            ' +1 / -1 requested this frame

' scroll offsets by id
Dim Shared As String scrIds(0 To 63)
Dim Shared As Long scrVals(0 To 63), scrN
' active scroll area stack
Dim Shared As Long scrStackN
Dim Shared As Long scrSave(0 To 7, 0 To 4)

' text block cache
Const BLK_CACHE = 48
Dim Shared As TxtBlock blkCache(0 To BLK_CACHE - 1)
Dim Shared As String blkKey(0 To BLK_CACHE - 1)
Dim Shared As Long blkUsed(0 To BLK_CACHE - 1)

Sub Ui_Init()
    gUi.scale = 1
    gUi.textScale = 1
    ReDim focPrev(0 To 63): ReDim focCur(0 To 63)
End Sub

Function Ui_S(ByVal v As Single) As Long
    Return CLng(v * gUi.scale)
End Function

Function Ui_FS(ByVal kind As Long) As Long
    Dim As Single base1
    Select Case kind
    Case FS_SMALL: base1 = 13
    Case FS_BODY: base1 = 16
    Case FS_LARGE: base1 = 20
    Case FS_TITLE: base1 = 27
    Case Else: base1 = 40
    End Select
    Dim As Long px = CLng(base1 * gUi.scale * gUi.textScale)
    If px < 9 Then px = 9
    Return px
End Function

Function Ui_MirX(ByVal x As Long, ByVal w As Long, ByVal cx As Long, ByVal cw As Long) As Long
    If gUi.rtl Then Return cx + cw - (x - cx) - w
    Return x
End Function

Sub Ui_BeginFrame(ByRef cv As Canvas, ByRef ist As InputState, ByVal now As Double, ByVal scalePct As Long, ByVal textPct As Long, ByVal rtl As Long)
    gUi.cv = @cv
    gUi.ist = @ist
    gUi.w = cv.w: gUi.h = cv.h
    Dim As Single s = cv.w / 1280.0
    If cv.h / 760.0 < s Then s = cv.h / 760.0
    If s < 0.62 Then s = 0.62
    gUi.scale = s * scalePct / 100.0
    gUi.textScale = textPct / 100.0
    gUi.rtl = rtl
    gUi.now = now
    gUi.frame += 1
    gUi.hot = ""
    gUi.blocked = 0
    gUi.ix0 = 0: gUi.iy0 = 0: gUi.ix1 = cv.w: gUi.iy1 = cv.h
    gUi.cursor = CURSOR_ARROW
    gUi.anim = 0
    gUi.mouseUsed = 0
    gUi.textFocus = 0
    scrStackN = 0
    ' keyboard focus navigation (Tab / Shift+Tab)
    tabDir = 0
    For i As Long = 0 To ist.keyN - 1
        If ist.keys(i) = KEY_TAB Then tabDir = IIf(ist.keyMods(i) And KM_SHIFT, -1, 1)
    Next
    If tabDir <> 0 AndAlso focPrevN > 0 Then
        Dim As Long cur = -1
        For i As Long = 0 To focPrevN - 1
            If focPrev(i) = gUi.focus Then cur = i: Exit For
        Next
        If cur < 0 Then
            cur = IIf(tabDir > 0, 0, focPrevN - 1)
        Else
            cur = (cur + tabDir + focPrevN) Mod focPrevN
        End If
        gUi.focus = focPrev(cur)
    End If
    focCurN = 0
    ' mouse press outside any focused widget clears keyboard focus
    If ist.mPressed Then gUi.focus = ""
    If ist.mReleased = 0 AndAlso ist.mDown = 0 Then gUi.active = ""
End Sub

Sub Ui_Focusable(ByRef id As String)
    If gUi.blocked Then Exit Sub
    If focCurN > UBound(focCur) Then ReDim Preserve focCur(0 To focCurN * 2)
    focCur(focCurN) = id
    focCurN += 1
End Sub

Sub Ui_SetFocus(ByRef id As String)
    gUi.focus = id
End Sub

Sub Ui_Block(ByVal b As Long)
    gUi.blocked = b
End Sub

Function Ui_Hover(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long) As Boolean
    If gUi.blocked Then Return False
    Dim As Long mx = gUi.ist->mx, my = gUi.ist->my
    If mx < gUi.ix0 OrElse mx >= gUi.ix1 OrElse my < gUi.iy0 OrElse my >= gUi.iy1 Then Return False
    Return mx >= x AndAlso mx < x + w AndAlso my >= y AndAlso my < y + h
End Function

Function Ui_ClickIn(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long) As Boolean
    Return gUi.ist->mPressed <> 0 AndAlso Ui_Hover(x, y, w, h)
End Function

Function Ui_KeyPressed(ByVal k As Long, ByVal mods As Long = 0) As Boolean
    If gUi.blocked Then Return False
    For i As Long = 0 To gUi.ist->keyN - 1
        If gUi.ist->keys(i) = k Then
            ' while typing, printable keys belong to the text field
            If gUi.textFocus AndAlso k >= 33 AndAlso (gUi.ist->keyMods(i) And KM_CTRL) = 0 Then Return False
            If mods = -1 OrElse (gUi.ist->keyMods(i) And (KM_CTRL Or KM_ALT)) = (mods And (KM_CTRL Or KM_ALT)) Then Return True
        End If
    Next
    Return False
End Function

Function Ui_AnyKey() As Boolean
    Return gUi.ist->keyN > 0 OrElse gUi.ist->mPressed <> 0
End Function

Sub Ui_Tip(ByRef id As String, ByRef tip As String)
    If tip = "" Then Exit Sub
    If gUi.tipId <> id Then
        gUi.tipId = id
        gUi.tipStart = gUi.now
    End If
    gUi.tipText = tip
    gUi.tipX = gUi.ist->mx
    gUi.tipY = gUi.ist->my
End Sub

' focus ring for keyboard users
Private Sub FocusRing(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByVal r As Single)
    Cv_RoundRectOutline(*gUi.cv, x - 3, y - 3, w + 6, h + 6, r + 3, Ui_S(2.5) + 1, gTheme.focus)
End Sub

Private Function WidgetInteract(ByRef id As String, ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByVal enabled As Long, ByRef clicked As Long) As Long
    ' returns hover state; sets clicked when activated by mouse or keyboard
    clicked = 0
    If enabled = 0 Then Return 0
    Ui_Focusable(id)
    Dim As Long hov = IIf(Ui_Hover(x, y, w, h), 1, 0)
    If hov Then
        gUi.hot = id
        gUi.cursor = CURSOR_HAND
        If gUi.ist->mPressed Then gUi.active = id: gUi.mouseUsed = 1
        If gUi.ist->mReleased AndAlso gUi.active = id Then clicked = 1: gUi.focus = ""
    End If
    If gUi.focus = id AndAlso gUi.blocked = 0 Then
        For i As Long = 0 To gUi.ist->keyN - 1
            If gUi.ist->keys(i) = KEY_ENTER OrElse gUi.ist->keys(i) = KEY_SPACE Then clicked = 1
        Next
    End If
    Return hov
End Function

Function Ui_Button(ByRef id As String, ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByRef label As String, ByVal kind As Long = BTN_NORMAL, ByVal enabled As Long = 1, ByRef tip As String = "") As Boolean
    ' layout audit: a button outside the window (not inside a scroll area) cannot be reached
    If gUi.cv->clipSP = 0 AndAlso (x < 0 OrElse y < 0 OrElse x + w > gUi.cv->w OrElse y + h > gUi.cv->h) Then Txt_AuditAdd("offscreen button: " & id & " (" & label & ")")
    Dim As Long clicked
    Dim As Long hov = WidgetInteract(id, x, y, w, h, enabled, clicked)
    Dim As ULong bg, fg, bd
    Select Case kind
    Case BTN_PRIMARY, BTN_SELECTED
        bg = gTheme.accent: fg = gTheme.accentText: bd = gTheme.accent
        If hov Then bg = Col_Mix(gTheme.accent, &hFFFFFFFF, 0.12)
    Case BTN_DANGER
        bg = gTheme.button: fg = gTheme.danger: bd = gTheme.danger
        If hov Then bg = gTheme.buttonHover
    Case BTN_FLAT
        bg = 0: fg = gTheme.text: bd = 0
        If hov Then bg = gTheme.buttonHover
    Case Else
        bg = gTheme.button: fg = gTheme.buttonText: bd = gTheme.border
        If hov Then bg = gTheme.buttonHover
    End Select
    If enabled = 0 Then
        fg = Col_Mix(fg, bg Or &hFF000000, 0.55)
        If kind = BTN_PRIMARY Then bg = Col_Mix(gTheme.accent, gTheme.panel, 0.5)
    End If
    Dim As Single r = Ui_S(7)
    If gUi.active = id AndAlso hov Then y += 1
    If bg <> 0 Then
        If kind <> BTN_FLAT Then Cv_FillRoundRect(*gUi.cv, x, y + Ui_S(2), w, h, r, gTheme.shadow)
        Cv_FillRoundRect(*gUi.cv, x, y, w, h, r, bg)
    End If
    If bd <> 0 AndAlso kind <> BTN_PRIMARY AndAlso kind <> BTN_SELECTED Then Cv_RoundRectOutline(*gUi.cv, x, y, w, h, r, 1, bd)
    Dim As Long fs = Ui_FS(FS_BODY)
    If h < Ui_S(30) Then fs = Ui_FS(FS_SMALL)
    Txt_DrawBox(*gUi.cv, x + Ui_S(8), y, w - Ui_S(16), h, label, IIf(kind = BTN_PRIMARY, FACE_BOLD, FACE_REGULAR), fs, fg, ALIGN_CENTER, IIf(gUi.rtl, 1, 0))
    If gUi.focus = id Then FocusRing(x, y, w, h, r)
    If hov Then Ui_Tip(id, tip)
    Return clicked <> 0
End Function

Function Ui_Check(ByRef id As String, ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByRef label As String, ByRef v As Long, ByRef tip As String = "") As Boolean
    Dim As Long clicked
    Dim As Long hov = WidgetInteract(id, x, y, w, h, 1, clicked)
    If clicked Then v = IIf(v, 0, 1)
    Dim As Long bs = Ui_S(20)
    Dim As Long bx = Ui_MirX(x, bs, x, w), by = y + (h - bs) \ 2
    If hov Then Cv_FillRoundRect(*gUi.cv, x - Ui_S(4), y, w + Ui_S(8), h, Ui_S(6), Col_Alpha(gTheme.buttonHover, 140))
    Cv_FillRoundRect(*gUi.cv, bx, by, bs, bs, Ui_S(4), IIf(v, gTheme.accent, gTheme.inputBg))
    Cv_RoundRectOutline(*gUi.cv, bx, by, bs, bs, Ui_S(4), 1.5, IIf(v, gTheme.accent, gTheme.textDim))
    If v Then
        ' check mark
        Cv_Line(*gUi.cv, bx + bs * 0.22, by + bs * 0.52, bx + bs * 0.42, by + bs * 0.72, Ui_S(2.6), gTheme.accentText)
        Cv_Line(*gUi.cv, bx + bs * 0.42, by + bs * 0.72, bx + bs * 0.78, by + bs * 0.3, Ui_S(2.6), gTheme.accentText)
    End If
    Dim As Long tx = Ui_MirX(x + bs + Ui_S(10), w - bs - Ui_S(10), x, w)
    Txt_DrawBox(*gUi.cv, tx, y, w - bs - Ui_S(10), h, label, FACE_REGULAR, Ui_FS(FS_BODY), gTheme.text, ALIGN_START, IIf(gUi.rtl, 1, 0))
    If gUi.focus = id Then FocusRing(x, y, w, h, Ui_S(6))
    If hov Then Ui_Tip(id, tip)
    Return clicked <> 0
End Function

Private Function OptCount(ByRef opts As String) As Long
    If opts = "" Then Return 0
    Dim As Long n = 1
    For i As Long = 0 To Len(opts) - 1
        If opts[i] = Asc("|") Then n += 1
    Next
    Return n
End Function

Private Function OptAt(ByRef opts As String, ByVal idx As Long) As String
    Dim As Long a = 1, k = 0
    Do
        Dim As Long b = InStr(a, opts, "|")
        If b = 0 Then b = Len(opts) + 1
        If k = idx Then Return Mid(opts, a, b - a)
        If b > Len(opts) Then Exit Do
        a = b + 1: k += 1
    Loop
    Return ""
End Function

' label at the start side, a value box with previous/next arrows at the end side
Function Ui_Choice(ByRef id As String, ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByRef label As String, ByRef opts As String, ByRef idx As Long, ByRef tip As String = "") As Boolean
    Dim As Long n = OptCount(opts)
    If n = 0 Then Return False
    If idx < 0 OrElse idx >= n Then idx = 0
    Dim As Long bw = w * 45 \ 100
    If label = "" Then bw = w
    Dim As Long bx = Ui_MirX(x + w - bw, bw, x, w)
    Dim As Long changed = 0
    Ui_Focusable(id)
    Dim As Long hov = IIf(Ui_Hover(bx, y, bw, h), 1, 0)
    Dim As Long aw = Ui_S(30)
    ' "previous" arrow is on the start side
    Dim As Long prevX = IIf(gUi.rtl, bx + bw - aw, bx), nextX = IIf(gUi.rtl, bx, bx + bw - aw)
    If hov Then
        gUi.hot = id: gUi.cursor = CURSOR_HAND
        If gUi.ist->mPressed Then
            gUi.mouseUsed = 1
            Dim As Long mx = gUi.ist->mx
            If mx >= prevX AndAlso mx < prevX + aw Then
                idx = (idx - 1 + n) Mod n
            Else
                idx = (idx + 1) Mod n
            End If
            changed = 1
        End If
        If gUi.ist->wheel <> 0 Then
            idx = (idx + IIf(gUi.ist->wheel < 0, 1, -1) + n) Mod n
            changed = 1
        End If
    End If
    If gUi.focus = id AndAlso gUi.blocked = 0 Then
        For i As Long = 0 To gUi.ist->keyN - 1
            Dim As Long k = gUi.ist->keys(i)
            If k = KEY_LEFT Then idx = (idx + IIf(gUi.rtl, 1, -1) + n) Mod n: changed = 1
            If k = KEY_RIGHT OrElse k = KEY_ENTER OrElse k = KEY_SPACE Then idx = (idx + IIf(gUi.rtl AndAlso k = KEY_RIGHT, -1, 1) + n) Mod n: changed = 1
        Next
    End If
    If label <> "" Then
        Dim As Long lx = Ui_MirX(x, w - bw - Ui_S(8), x, w)
        Txt_DrawBox(*gUi.cv, lx, y, w - bw - Ui_S(8), h, label, FACE_REGULAR, Ui_FS(FS_BODY), gTheme.text, ALIGN_START, IIf(gUi.rtl, 1, 0))
    End If
    Cv_FillRoundRect(*gUi.cv, bx, y, bw, h, Ui_S(6), IIf(hov, gTheme.buttonHover, gTheme.button))
    Cv_RoundRectOutline(*gUi.cv, bx, y, bw, h, Ui_S(6), 1, gTheme.border)
    ' arrows (triangles)
    Dim As Single cy = y + h / 2, tsz = Ui_S(5)
    For side As Long = 0 To 1
        Dim As Single ax = IIf(side = 0, prevX, nextX) + aw / 2
        Dim As Long pointsLeft = IIf(side = 0, IIf(gUi.rtl, 0, 1), IIf(gUi.rtl, 1, 0))
        Dim As Single xs(0 To 2), ys(0 To 2)
        If pointsLeft Then
            xs(0) = ax - tsz: ys(0) = cy: xs(1) = ax + tsz * 0.6: ys(1) = cy - tsz: xs(2) = ax + tsz * 0.6: ys(2) = cy + tsz
        Else
            xs(0) = ax + tsz: ys(0) = cy: xs(1) = ax - tsz * 0.6: ys(1) = cy - tsz: xs(2) = ax - tsz * 0.6: ys(2) = cy + tsz
        End If
        Cv_FillPoly(*gUi.cv, xs(), ys(), 3, gTheme.textDim)
    Next
    Txt_DrawBox(*gUi.cv, bx + aw, y, bw - 2 * aw, h, OptAt(opts, idx), FACE_REGULAR, Ui_FS(FS_BODY), gTheme.buttonText, ALIGN_CENTER, IIf(gUi.rtl, 1, 0))
    If gUi.focus = id Then FocusRing(bx, y, bw, h, Ui_S(6))
    If hov Then Ui_Tip(id, tip)
    Return changed <> 0
End Function

Function Ui_Slider(ByRef id As String, ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByRef label As String, ByRef v As Long, ByVal lo As Long, ByVal hi As Long, ByRef tip As String = "", ByRef suffix As String = "") As Boolean
    Dim As Long tw = w * 45 \ 100
    Dim As Long tx = Ui_MirX(x + w - tw, tw, x, w)
    Dim As Long changed = 0
    Ui_Focusable(id)
    Dim As Long hov = IIf(Ui_Hover(tx - Ui_S(6), y, tw + Ui_S(12), h), 1, 0)
    If hov Then
        gUi.hot = id: gUi.cursor = CURSOR_HAND
        If gUi.ist->mPressed Then gUi.active = id: gUi.mouseUsed = 1
        If gUi.ist->wheel <> 0 Then v += IIf(gUi.ist->wheel > 0, 1, -1) * IIf(hi - lo >= 50, 5, 1): changed = 1
    End If
    If gUi.active = id AndAlso gUi.ist->mDown Then
        Dim As Single t = (gUi.ist->mx - tx) / tw
        If gUi.rtl Then t = 1 - t
        If t < 0 Then t = 0
        If t > 1 Then t = 1
        Dim As Long nv = lo + CLng(t * (hi - lo))
        If nv <> v Then v = nv: changed = 1
    End If
    If gUi.focus = id AndAlso gUi.blocked = 0 Then
        Dim As Long stp = IIf(hi - lo >= 50, 5, 1)
        For i As Long = 0 To gUi.ist->keyN - 1
            Dim As Long k = gUi.ist->keys(i)
            If k = KEY_LEFT Then v += IIf(gUi.rtl, stp, -stp): changed = 1
            If k = KEY_RIGHT Then v += IIf(gUi.rtl, -stp, stp): changed = 1
        Next
    End If
    If v < lo Then v = lo
    If v > hi Then v = hi
    ' the number and its unit stay together left-to-right ("2 s", "32 MB") in Hebrew too
    Dim As String lab = label & "  " & Bidi_Iso(v & suffix)
    Dim As Long lx = Ui_MirX(x, w - tw - Ui_S(12), x, w)
    Txt_DrawBox(*gUi.cv, lx, y, w - tw - Ui_S(12), h, lab, FACE_REGULAR, Ui_FS(FS_BODY), gTheme.text, ALIGN_START, IIf(gUi.rtl, 1, 0))
    Dim As Single cy = y + h / 2
    Dim As Single t = (v - lo) / IIf(hi > lo, hi - lo, 1)
    Dim As Single kx = IIf(gUi.rtl, tx + tw * (1 - t), tx + tw * t)
    Cv_FillRoundRect(*gUi.cv, tx, cy - Ui_S(3), tw, Ui_S(6), Ui_S(3), gTheme.border)
    If gUi.rtl Then
        Cv_FillRoundRect(*gUi.cv, kx, cy - Ui_S(3), tx + tw - kx, Ui_S(6), Ui_S(3), gTheme.accent)
    Else
        Cv_FillRoundRect(*gUi.cv, tx, cy - Ui_S(3), kx - tx, Ui_S(6), Ui_S(3), gTheme.accent)
    End If
    Cv_FillCircle(*gUi.cv, kx, cy, Ui_S(9), IIf(hov OrElse gUi.active = id, gTheme.accent, gTheme.panel))
    Cv_Ring(*gUi.cv, kx, cy, Ui_S(9), 2, gTheme.accent)
    If gUi.focus = id Then FocusRing(tx, y, tw, h, Ui_S(6))
    If hov Then Ui_Tip(id, tip)
    Return changed <> 0
End Function

' Returns 1 when the text changed, 2 when Enter was pressed.
Function Ui_TextField(ByRef id As String, ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByRef txt As String, ByRef hint As String = "", ByVal secret As Long = 0, ByVal maxLen As Long = 300) As Long
    Dim As Long result = 0
    Ui_Focusable(id)
    Dim As Long hov = IIf(Ui_Hover(x, y, w, h), 1, 0)
    If hov Then
        gUi.hot = id: gUi.cursor = CURSOR_IBEAM
        If gUi.ist->mPressed Then gUi.focus = id: gUi.mouseUsed = 1: gUi.caret = Len(txt)
    End If
    Dim As Long foc = IIf(gUi.focus = id AndAlso gUi.blocked = 0, 1, 0)
    If foc Then
        gUi.textFocus = 1
        If gUi.caret > Len(txt) Then gUi.caret = Len(txt)
        If gUi.caret < 0 Then gUi.caret = 0
        ' typed text
        If gUi.ist->text <> "" AndAlso Len(txt) + Len(gUi.ist->text) <= maxLen Then
            txt = Left(txt, gUi.caret) & gUi.ist->text & Mid(txt, gUi.caret + 1)
            gUi.caret += Len(gUi.ist->text)
            result = 1
        End If
        For i As Long = 0 To gUi.ist->keyN - 1
            Dim As Long k = gUi.ist->keys(i), md = gUi.ist->keyMods(i)
            Select Case k
            Case KEY_BACKSPACE
                If gUi.caret > 0 Then
                    Dim As Long p = gUi.caret - 1
                    While p > 0 AndAlso (txt[p] And &hC0) = &h80: p -= 1: Wend
                    txt = Left(txt, p) & Mid(txt, gUi.caret + 1)
                    gUi.caret = p
                    result = 1
                End If
            Case KEY_DELETE
                If gUi.caret < Len(txt) Then
                    Dim As Long p = gUi.caret + 1
                    While p < Len(txt) AndAlso (txt[p] And &hC0) = &h80: p += 1: Wend
                    txt = Left(txt, gUi.caret) & Mid(txt, p + 1)
                    result = 1
                End If
            Case KEY_LEFT, KEY_RIGHT
                ' logical movement; in RTL text the arrow keys follow the visual direction
                Dim As Long fwd = IIf(k = KEY_RIGHT, 1, 0)
                If Bidi_HasRTL(txt) Then fwd = 1 - fwd
                If fwd Then
                    If gUi.caret < Len(txt) Then
                        gUi.caret += 1
                        While gUi.caret < Len(txt) AndAlso (txt[gUi.caret] And &hC0) = &h80: gUi.caret += 1: Wend
                    End If
                Else
                    If gUi.caret > 0 Then
                        gUi.caret -= 1
                        While gUi.caret > 0 AndAlso (txt[gUi.caret] And &hC0) = &h80: gUi.caret -= 1: Wend
                    End If
                End If
            Case KEY_HOME: gUi.caret = 0
            Case KEY_END: gUi.caret = Len(txt)
            Case KEY_ENTER: result = 2
            Case Asc("v")
                If md And KM_CTRL Then
                    Dim As String cb = Plat_GetClipboard()
                    ' single line only
                    Dim As Long nl = InStr(cb, Any !"\r\n")
                    If nl > 0 Then cb = Left(cb, nl - 1)
                    If Len(txt) + Len(cb) <= maxLen Then
                        txt = Left(txt, gUi.caret) & cb & Mid(txt, gUi.caret + 1)
                        gUi.caret += Len(cb)
                        result = 1
                    End If
                End If
            Case Asc("c")
                If (md And KM_CTRL) AndAlso secret = 0 Then Plat_SetClipboard(txt)
            End Select
        Next
    End If
    Cv_FillRoundRect(*gUi.cv, x, y, w, h, Ui_S(6), gTheme.inputBg)
    Cv_RoundRectOutline(*gUi.cv, x, y, w, h, Ui_S(6), IIf(foc, 2, 1), IIf(foc, gTheme.focus, gTheme.border))
    Dim As String shown = txt
    If secret Then
        shown = ""
        For i As Long = 1 To Utf8_Len(txt): shown &= Utf8_Encode(&h2022): Next
    End If
    Dim As Long fs = Ui_FS(FS_BODY)
    Dim As Long pad = Ui_S(10)
    Cv_PushClip(*gUi.cv, x + 2, y, w - 4, h)
    If txt = "" Then
        Txt_DrawBox(*gUi.cv, x + pad, y, w - 2 * pad, h, hint, FACE_REGULAR, fs, gTheme.textDim, ALIGN_START, IIf(gUi.rtl, 1, 0))
    End If
    Dim As Long isR = IIf(secret, 0, IIf(Bidi_HasRTL(txt), 1, 0))
    If txt = "" Then isR = IIf(gUi.rtl, 1, 0)
    Dim As Long tw = Txt_Width(shown, FACE_REGULAR, fs)
    Dim As Long lh = Txt_LineHeight(FACE_REGULAR, fs)
    Dim As Long ty = y + (h - lh) \ 2
    Dim As Long tx
    ' keep the caret visible for long text
    Dim As String pre = Left(txt, gUi.caret)
    If secret Then
        pre = ""
        For i As Long = 1 To Utf8_Len(Left(txt, gUi.caret)): pre &= Utf8_Encode(&h2022): Next
    End If
    Dim As Long cw = Txt_Width(pre, FACE_REGULAR, fs)
    If isR Then
        ' right aligned; shift right when the caret would leave the box on the left
        tx = x + w - pad - tw
        Dim As Long caretX = tx + tw - cw
        If caretX < x + pad Then tx += (x + pad) - caretX
    Else
        tx = x + pad
        If cw > w - 2 * pad Then tx = x + w - pad - cw
    End If
    If txt <> "" Then Txt_Draw(*gUi.cv, tx, ty, shown, FACE_REGULAR, fs, gTheme.text, isR)
    If foc AndAlso (Int(gUi.now * 2) Mod 2) = 0 Then
        Dim As Long cx = IIf(isR, tx + tw - cw, tx + cw)
        Cv_FillRect(*gUi.cv, cx, ty + 2, Ui_S(2) + 1, lh - 4, gTheme.text)
    End If
    If foc Then gUi.anim = 1
    Cv_PopClip(*gUi.cv)
    Return result
End Function

Sub Ui_Label(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByRef txt As String, ByVal fs As Long, ByVal col As ULong, ByVal align As Long = ALIGN_START, ByVal face As Long = FACE_REGULAR)
    If gUi.cv->clipSP = 0 AndAlso (y + h > gUi.cv->h + 1 OrElse x + w > gUi.cv->w + 1 OrElse x < -1) Then Txt_AuditAdd("offscreen label: " & Left(txt, 40))
    Txt_DrawBox(*gUi.cv, x, y, w, h, txt, face, Ui_FS(fs), col, align, IIf(gUi.rtl, 1, 0))
End Sub

Sub Ui_Panel(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByVal alt As Long = 0)
    Dim As Single r = Ui_S(10)
    Cv_FillRoundRect(*gUi.cv, x, y + Ui_S(3), w, h, r, gTheme.shadow)
    Cv_FillRoundRect(*gUi.cv, x, y, w, h, r, IIf(alt, gTheme.panelAlt, gTheme.panel))
    Cv_RoundRectOutline(*gUi.cv, x, y, w, h, r, 1, gTheme.border)
End Sub

Private Function GetBlock(ByRef txt As String, ByVal fs As Long, ByVal w As Long, ByVal face As Long) As TxtBlock Ptr
    Dim As Long px = Ui_FS(fs)
    Dim As String key = px & ":" & w & ":" & face & ":" & gUi.rtl & ":" & txt
    Dim As Long oldest = 0
    For i As Long = 0 To BLK_CACHE - 1
        If blkUsed(i) <> 0 AndAlso blkKey(i) = key Then
            blkUsed(i) = gUi.frame
            Return @blkCache(i)
        End If
        If blkUsed(i) < blkUsed(oldest) Then oldest = i
    Next
    Blk_Build(blkCache(oldest), txt, face, px, w, IIf(gUi.rtl, 1, 0))
    blkKey(oldest) = key
    blkUsed(oldest) = gUi.frame
    Return @blkCache(oldest)
End Function

Function Ui_TextBlock(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByRef txt As String, ByVal fs As Long, ByVal col As ULong, ByVal align As Long = ALIGN_START, ByVal face As Long = FACE_REGULAR) As Long
    Dim As TxtBlock Ptr b = GetBlock(txt, fs, w, face)
    Blk_Draw(*gUi.cv, *b, x, y, col, align)
    Return b->height
End Function

Function Ui_TextHeight(ByRef txt As String, ByVal fs As Long, ByVal w As Long, ByVal face As Long = FACE_REGULAR) As Long
    Return GetBlock(txt, fs, w, face)->height
End Function

Private Function ScrIndex(ByRef id As String) As Long
    For i As Long = 0 To scrN - 1
        If scrIds(i) = id Then Return i
    Next
    If scrN < 64 Then
        scrIds(scrN) = id: scrVals(scrN) = 0: scrN += 1
        Return scrN - 1
    End If
    Return 0
End Function

Function Ui_ScrollGet(ByRef id As String) As Long
    Return scrVals(ScrIndex(id))
End Function

Sub Ui_ScrollTo(ByRef id As String, ByVal offset As Long)
    scrVals(ScrIndex(id)) = offset
End Sub

' Starts a clipped, scrollable area; returns the current offset (subtract from y of contents).
Function Ui_ScrollBegin(ByRef id As String, ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByVal contentH As Long) As Long
    ' an area squeezed to nothing (large scale, small window) must not break the layout maths
    If h < 1 Then h = 1
    If w < 1 Then w = 1
    Dim As Long si = ScrIndex(id)
    Dim As Long maxOff = contentH - h
    If maxOff < 0 Then maxOff = 0
    If Ui_Hover(x, y, w, h) AndAlso gUi.ist->wheel <> 0 Then
        scrVals(si) -= gUi.ist->wheel * Ui_S(48)
    End If
    ' scrollbar dragging
    Dim As Long sbw = Ui_S(8)
    Dim As Long sbx = IIf(gUi.rtl, x + 2, x + w - sbw - 2)
    If maxOff > 0 Then
        Dim As String sid = id & ".bar"
        If Ui_Hover(sbx - 4, y, sbw + 8, h) Then
            gUi.cursor = CURSOR_HAND
            If gUi.ist->mPressed Then gUi.active = sid: gUi.mouseUsed = 1
        End If
        If gUi.active = sid AndAlso gUi.ist->mDown Then
            Dim As Single t = (gUi.ist->my - y) / h
            scrVals(si) = CLng(t * contentH - h / 2)
        End If
    End If
    If scrVals(si) > maxOff Then scrVals(si) = maxOff
    If scrVals(si) < 0 Then scrVals(si) = 0
    ' save and set clip
    If scrStackN < 8 Then
        scrSave(scrStackN, 0) = gUi.ix0: scrSave(scrStackN, 1) = gUi.iy0
        scrSave(scrStackN, 2) = gUi.ix1: scrSave(scrStackN, 3) = gUi.iy1
        scrStackN += 1
    End If
    If x > gUi.ix0 Then gUi.ix0 = x
    If y > gUi.iy0 Then gUi.iy0 = y
    If x + w < gUi.ix1 Then gUi.ix1 = x + w
    If y + h < gUi.iy1 Then gUi.iy1 = y + h
    Cv_PushClip(*gUi.cv, x, y, w, h)
    If maxOff > 0 AndAlso contentH > 0 AndAlso h > 0 Then
        Dim As Long th = h * h \ contentH
        If th < Ui_S(24) Then th = Ui_S(24)
        Dim As Long ty = y + (h - th) * scrVals(si) \ maxOff
        Cv_FillRoundRect(*gUi.cv, sbx, y + 2, sbw, h - 4, sbw / 2, Col_Alpha(gTheme.border, 120))
        Cv_FillRoundRect(*gUi.cv, sbx, ty, sbw, th, sbw / 2, gTheme.textDim)
    End If
    Return scrVals(si)
End Function

Sub Ui_ScrollEnd()
    Cv_PopClip(*gUi.cv)
    If scrStackN > 0 Then
        scrStackN -= 1
        gUi.ix0 = scrSave(scrStackN, 0): gUi.iy0 = scrSave(scrStackN, 1)
        gUi.ix1 = scrSave(scrStackN, 2): gUi.iy1 = scrSave(scrStackN, 3)
    End If
End Sub

Sub Ui_Toast(ByRef msg As String, ByVal kind As Long = TOAST_INFO)
    gUi.toastMsg = msg
    gUi.toastKind = kind
    gUi.toastUntil = gUi.now + 3.5
End Sub

Function Ui_DialogBegin(ByVal w As Long, ByVal h As Long, ByRef title As String) As URect
    gUi.blocked = 0
    Cv_FillRect(*gUi.cv, 0, 0, gUi.w, gUi.h, &h80000000)
    If w > gUi.w - Ui_S(20) Then w = gUi.w - Ui_S(20)
    If h > gUi.h - Ui_S(20) Then h = gUi.h - Ui_S(20)
    Dim As URect r
    r.x = (gUi.w - w) \ 2: r.y = (gUi.h - h) \ 2: r.w = w: r.h = h
    Ui_Panel(r.x, r.y, r.w, r.h)
    Dim As Long th = Ui_S(44)
    Ui_Label(r.x + Ui_S(20), r.y + Ui_S(8), r.w - Ui_S(40), th, title, FS_LARGE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    Cv_FillRect(*gUi.cv, r.x + Ui_S(16), r.y + th + Ui_S(8), r.w - Ui_S(32), 1, gTheme.border)
    Dim As URect c
    c.x = r.x + Ui_S(20): c.y = r.y + th + Ui_S(18): c.w = r.w - Ui_S(40): c.h = r.h - th - Ui_S(30)
    Return c
End Function

Function Ui_BadgeWidth(ByRef txt As String, ByVal h As Long) As Long
    Return Txt_Width(txt, FACE_BOLD, Ui_FS(FS_SMALL)) + h
End Function

Sub Ui_Badge(ByVal x As Long, ByVal y As Long, ByVal h As Long, ByRef txt As String, ByVal bg As ULong, ByVal fg As ULong, ByVal alignEnd As Long = 0)
    Dim As Long w = Ui_BadgeWidth(txt, h)
    If alignEnd Then x -= w
    Cv_FillRoundRect(*gUi.cv, x, y, w, h, h / 2, bg)
    Txt_DrawBox(*gUi.cv, x, y, w, h, txt, FACE_BOLD, Ui_FS(FS_SMALL), fg, ALIGN_CENTER, -1)
End Sub

Sub Ui_EndFrame()
    ' tooltip after a short hover
    If gUi.hot <> gUi.tipId Then gUi.tipId = "": gUi.tipText = ""
    If gUi.tipId <> "" AndAlso gUi.tipText <> "" AndAlso gUi.now - gUi.tipStart > 0.55 Then
        Dim As Long fs = Ui_FS(FS_SMALL)
        Dim As Long maxW = Ui_S(320)
        Dim As Long tw = Txt_Width(gUi.tipText, FACE_REGULAR, fs)
        If tw > maxW Then tw = maxW
        Dim As Long th = Ui_TextHeight(gUi.tipText, FS_SMALL, tw)
        Dim As Long bx = gUi.tipX + Ui_S(14), by = gUi.tipY + Ui_S(20)
        If bx + tw + Ui_S(16) > gUi.w Then bx = gUi.w - tw - Ui_S(20)
        If by + th + Ui_S(12) > gUi.h Then by = gUi.tipY - th - Ui_S(20)
        Cv_FillRoundRect(*gUi.cv, bx, by + 2, tw + Ui_S(16), th + Ui_S(10), Ui_S(6), gTheme.shadow)
        Cv_FillRoundRect(*gUi.cv, bx, by, tw + Ui_S(16), th + Ui_S(10), Ui_S(6), gTheme.text)
        Ui_TextBlock(bx + Ui_S(8), by + Ui_S(5), tw + 1, gUi.tipText, FS_SMALL, gTheme.panel)
    ElseIf gUi.tipId <> "" Then
        gUi.anim = 1
    End If
    ' toast
    If gUi.toastMsg <> "" AndAlso gUi.now < gUi.toastUntil Then
        Dim As Long fs = Ui_FS(FS_BODY)
        Dim As Long maxW = gUi.w * 6 \ 10
        Dim As Long tw = Txt_Width(gUi.toastMsg, FACE_REGULAR, fs)
        If tw > maxW Then tw = maxW
        Dim As Long th = Ui_TextHeight(gUi.toastMsg, FS_BODY, tw)
        Dim As Long bw = tw + Ui_S(36), bh = th + Ui_S(20)
        ' below the top bar, where it does not cover board or navigation controls
        Dim As Long bx = (gUi.w - bw) \ 2, by = Ui_S(62)
        Dim As ULong bg = Col_Mix(gTheme.text, gTheme.panel, 0.08)
        Cv_FillRoundRect(*gUi.cv, bx, by + 3, bw, bh, Ui_S(10), gTheme.shadow)
        Cv_FillRoundRect(*gUi.cv, bx, by, bw, bh, Ui_S(10), bg)
        Dim As ULong mark = IIf(gUi.toastKind = TOAST_GOOD, gTheme.good, IIf(gUi.toastKind = TOAST_BAD, gTheme.danger, gTheme.accent))
        Cv_FillRoundRect(*gUi.cv, IIf(gUi.rtl, bx + bw - Ui_S(8), bx), by, Ui_S(8), bh, Ui_S(4), mark)
        Ui_TextBlock(bx + Ui_S(18), by + Ui_S(10), tw + 1, gUi.toastMsg, FS_BODY, gTheme.panel)
        gUi.anim = 1
    End If
    Plat_SetCursor(gUi.cursor)
    ' keep this frame's focus order for Tab navigation in the next frame
    If focCurN > 0 Then
        If UBound(focPrev) < focCurN - 1 Then ReDim focPrev(0 To focCurN)
        For i As Long = 0 To focCurN - 1: focPrev(i) = focCur(i): Next
    End If
    focPrevN = focCurN
End Sub
