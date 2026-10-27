' text.bas - font fallback, glyph cache and bidi text layout
#include once "text.bi"
#include once "bidi.bi"

Const MAX_FONTS = 8
Dim Shared As TtfFont gFonts(0 To MAX_FONTS - 1)
Dim Shared As Long gFontCount
Dim Shared As Long faceChain(0 To FACE_COUNT - 1, 0 To 5), faceChainN(0 To FACE_COUNT - 1)
Dim Shared As Long Ptr faceMap(0 To FACE_COUNT - 1)     ' BMP code point -> packed (font, glyph)
Dim Shared As ULong gAccent = &hFF2F6FB0
Dim Shared As Long gMissing

' glyph bitmap cache
Const GC_SIZE = 16384
Type GCEntry
    key As ULongInt
    used As Long
    gb As GlyphBitmap
End Type
Dim Shared As GCEntry Ptr gCache
Dim Shared As Long gCacheCount

Private Function LoadFont(ByRef path As String) As Long
    If gFontCount >= MAX_FONTS Then Return -1
    If Not Ttf_Load(gFonts(gFontCount), path) Then Return -1
    gFontCount += 1
    Return gFontCount - 1
End Function

Function Txt_Init(ByRef fontDir As String) As Boolean
    gFontCount = 0
    Dim As Long fReg = LoadFont(fontDir & "/NotoSans-Regular.ttf")
    Dim As Long fBold = LoadFont(fontDir & "/NotoSans-Bold.ttf")
    Dim As Long fHeb = LoadFont(fontDir & "/NotoSansHebrew-Regular.ttf")
    Dim As Long fHebB = LoadFont(fontDir & "/NotoSansHebrew-Bold.ttf")
    Dim As Long fMono = LoadFont(fontDir & "/NotoSansMono-Regular.ttf")
    Dim As Long fSym = LoadFont(fontDir & "/NotoSansSymbols2-Regular.ttf")
    Dim As Long fDV = LoadFont(fontDir & "/DejaVuSans.ttf")
    LoadFont(fontDir & "/FreeSerif.ttf")      ' used only for one of the piece sets
    If fReg < 0 Then Return False
    If fBold < 0 Then fBold = fReg
    If fHebB < 0 Then fHebB = fHeb
    If fMono < 0 Then fMono = fReg
    Dim As Long chains(0 To FACE_COUNT - 1, 0 To 3) = {{fReg, fHeb, fSym, fDV}, {fBold, fHebB, fSym, fDV}, {fMono, fHeb, fSym, fDV}}
    For f As Long = 0 To FACE_COUNT - 1
        faceChainN(f) = 0
        For k As Long = 0 To 3
            If chains(f, k) >= 0 Then faceChain(f, faceChainN(f)) = chains(f, k): faceChainN(f) += 1
        Next
        If faceMap(f) = 0 Then faceMap(f) = Allocate(65536 * SizeOf(Long))
        For i As Long = 0 To 65535: faceMap(f)[i] = -1: Next
    Next
    If gCache = 0 Then gCache = Callocate(GC_SIZE, SizeOf(GCEntry))
    Return True
End Function

Private Sub ClearCache()
    If gCache = 0 Then Exit Sub
    For i As Long = 0 To GC_SIZE - 1
        If gCache[i].used AndAlso gCache[i].gb.mask Then Deallocate(gCache[i].gb.mask)
        gCache[i].used = 0
        gCache[i].gb.mask = 0
    Next
    gCacheCount = 0
End Sub

Sub Txt_Shutdown()
    ClearCache()
    For i As Long = 0 To gFontCount - 1: Ttf_Free(gFonts(i)): Next
    gFontCount = 0
End Sub

Function Txt_Font(ByVal idx As Long) As TtfFont Ptr
    If idx < 0 OrElse idx >= gFontCount Then Return 0
    Return @gFonts(idx)
End Function

Function Txt_FontByName(ByRef fileName As String) As Long
    For i As Long = 0 To gFontCount - 1
        If InStr(gFonts(i).fileName, fileName) > 0 Then Return i
    Next
    Return -1
End Function

Function Txt_MissingGlyphs() As Long
    Return gMissing
End Function

Sub Txt_SetAccent(ByVal col As ULong)
    gAccent = col
End Sub

' Returns glyph index (0 = .notdef) and the font that has it.
Function Txt_GlyphFor(ByVal face As Long, ByVal cp As Long, ByRef fontIdx As Long) As Long
    If face < 0 OrElse face >= FACE_COUNT Then face = 0
    If cp >= 0 AndAlso cp < 65536 Then
        Dim As Long v = faceMap(face)[cp]
        If v >= 0 Then
            fontIdx = v Shr 16
            Return v And &hFFFF
        End If
    End If
    For k As Long = 0 To faceChainN(face) - 1
        Dim As Long fi = faceChain(face, k)
        Dim As Long gi = Ttf_GlyphIndex(gFonts(fi), cp)
        If gi > 0 Then
            fontIdx = fi
            If cp >= 0 AndAlso cp < 65536 Then faceMap(face)[cp] = (fi Shl 16) Or gi
            Return gi
        End If
    Next
    fontIdx = faceChain(face, 0)
    If cp >= 0 AndAlso cp < 65536 Then faceMap(face)[cp] = (fontIdx Shl 16)
    If cp > 32 Then gMissing += 1
    Return 0
End Function

Function Txt_GetGlyph(ByVal fontIdx As Long, ByVal gi As Long, ByVal size As Long) As GlyphBitmap Ptr
    If gCache = 0 OrElse fontIdx < 0 OrElse fontIdx >= gFontCount Then Return 0
    If size < 1 Then size = 1
    If size > 2000 Then size = 2000
    Dim As ULongInt key = (CULngInt(fontIdx + 1) Shl 40) Or (CULngInt(gi) Shl 16) Or CULngInt(size)
    Dim As ULong h = CULng((key * &h9E3779B97F4A7C15ull) Shr 40) And (GC_SIZE - 1)
    While gCache[h].used
        If gCache[h].key = key Then Return @gCache[h].gb
        h = (h + 1) And (GC_SIZE - 1)
    Wend
    If gCacheCount > GC_SIZE * 3 \ 4 Then
        ClearCache()
        h = CULng((key * &h9E3779B97F4A7C15ull) Shr 40) And (GC_SIZE - 1)
    End If
    gCache[h].used = 1
    gCache[h].key = key
    Ttf_Render(gFonts(fontIdx), gi, size, gCache[h].gb)
    gCacheCount += 1
    Return @gCache[h].gb
End Function

Function Txt_LineHeight(ByVal face As Long, ByVal size As Long) As Long
    If gFontCount = 0 Then Return size
    Dim As TtfFont Ptr f = @gFonts(faceChain(face, 0))
    Return CLng((f->ascender - f->descender + f->lineGap) * size / f->unitsPerEm + 0.5)
End Function

Function Txt_Ascent(ByVal face As Long, ByVal size As Long) As Long
    If gFontCount = 0 Then Return size
    Dim As TtfFont Ptr f = @gFonts(faceChain(face, 0))
    Return CLng((f->ascender + f->lineGap / 2) * size / f->unitsPerEm + 0.5)
End Function

' ---- markup ----
Private Function ParseMarkup(ByRef s As String, cps() As Long, sty() As Long) As Long
    Dim As Long raw(Any)
    Dim As Long n = Utf8_Decode(s, raw())
    ReDim cps(0 To n + 8)
    ReDim sty(0 To n + 8)
    Dim As Long m = 0, accent = 0, bold = 0
    Dim As Long i = 0
    While i < n
        Dim As Long cp = raw(i)
        If cp = 96 Then
            If m + 2 > UBound(cps) Then ReDim Preserve cps(0 To m + 16): ReDim Preserve sty(0 To m + 16)
            accent = 1 - accent
            cps(m) = IIf(accent, CP_LRI, CP_PDI)
            sty(m) = IIf(bold, STY_BOLD, 0)
            m += 1
            i += 1
            Continue While
        End If
        If cp = 42 AndAlso i + 1 < n AndAlso raw(i + 1) = 42 Then
            bold = 1 - bold
            i += 2
            Continue While
        End If
        If m > UBound(cps) Then ReDim Preserve cps(0 To m + 16): ReDim Preserve sty(0 To m + 16)
        cps(m) = cp
        sty(m) = IIf(accent, STY_ACCENT, 0) Or IIf(bold, STY_BOLD, 0)
        m += 1
        i += 1
    Wend
    If accent Then
        If m > UBound(cps) Then ReDim Preserve cps(0 To m + 1): ReDim Preserve sty(0 To m + 1)
        cps(m) = CP_PDI: sty(m) = 0: m += 1
    End If
    Return m
End Function

Private Function IsInvisible(ByVal cp As Long) As Boolean
    Dim As Long c = Bidi_Class(cp)
    Return c = BC_BN OrElse c = BC_LRI OrElse c = BC_RLI OrElse c = BC_FSI OrElse c = BC_PDI OrElse c = BC_B OrElse cp = CP_LRM OrElse cp = CP_RLM
End Function

Private Function AdvanceOf(ByVal face As Long, ByVal sty As Long, ByVal cp As Long, ByVal size As Long) As Single
    If IsInvisible(cp) Then Return 0
    If cp = 9 Then cp = 32
    Dim As Long fc = face
    If (sty And STY_BOLD) AndAlso face = FACE_REGULAR Then fc = FACE_BOLD
    Dim As Long fi
    Dim As Long gi = Txt_GlyphFor(fc, cp, fi)
    Return Ttf_AdvanceUnits(gFonts(fi), gi) * size / gFonts(fi).unitsPerEm
End Function

' Draws (or measures) a run in visual order. ord() holds logical indices left to right.
Private Function DrawVisual(ByRef cv As Canvas, cps() As Long, sty() As Long, lev() As Long, ord() As Long, ByVal count As Long, ByVal x As Single, ByVal baseline As Long, ByVal face As Long, ByVal size As Long, ByVal col As ULong, ByVal doDraw As Long) As Single
    Dim As Single pen = x
    For k As Long = 0 To count - 1
        Dim As Long i = ord(k)
        Dim As Long cp = cps(i)
        If IsInvisible(cp) Then Continue For
        If cp = 9 Then cp = 32
        If lev(i) And 1 Then cp = Bidi_Mirror(cp)
        Dim As Long fc = face
        If (sty(i) And STY_BOLD) AndAlso face = FACE_REGULAR Then fc = FACE_BOLD
        Dim As Long fi
        Dim As Long gi = Txt_GlyphFor(fc, cp, fi)
        Dim As Single adv = Ttf_AdvanceUnits(gFonts(fi), gi) * size / gFonts(fi).unitsPerEm
        If doDraw AndAlso cp <> 32 Then
            Dim As GlyphBitmap Ptr g = Txt_GetGlyph(fi, gi, size)
            If g AndAlso g->mask Then
                Dim As ULong c = IIf(sty(i) And STY_ACCENT, gAccent, col)
                Cv_BlitMask(cv, CLng(Int(pen + 0.5)) + g->left, baseline + g->top, g->mask, g->w, g->h, c)
            End If
        End If
        pen += adv
    Next
    Return pen - x
End Function

Function Txt_Width(ByRef s As String, ByVal face As Long, ByVal size As Long) As Long
    Dim As Long cps(Any), sty(Any)
    Dim As Long n = ParseMarkup(s, cps(), sty())
    Dim As Single w = 0
    For i As Long = 0 To n - 1
        w += AdvanceOf(face, sty(i), cps(i), size)
    Next
    Return CLng(w + 0.5)
End Function

' Single line; x is the left edge of the text, y the top of the line box.
Sub Txt_Draw(ByRef cv As Canvas, ByVal x As Long, ByVal y As Long, ByRef s As String, ByVal face As Long, ByVal size As Long, ByVal col As ULong, ByVal rtl As Long)
    Dim As Long cps(Any), sty(Any), lev(Any), ord(Any)
    Dim As Long n = ParseMarkup(s, cps(), sty())
    If n = 0 Then Exit Sub
    Dim As Long bl = Bidi_Levels(cps(), n, IIf(rtl < 0, -1, IIf(rtl, 1, 0)), lev())
    Bidi_ReorderLine(cps(), lev(), 0, n, bl, ord())
    DrawVisual(cv, cps(), sty(), lev(), ord(), n, x, y + Txt_Ascent(face, size), face, size, col, 1)
End Sub

' Single line inside a box, vertically centred, aligned (ALIGN_START follows the direction).
Dim Shared As Long auditOn, auditN
Dim Shared As String auditItem(0 To 255)

Sub Txt_AuditEnable(ByVal on1 As Long)
    auditOn = on1
End Sub

Sub Txt_AuditReset()
    auditN = 0
End Sub

Function Txt_AuditCount() As Long
    Return auditN
End Function

Function Txt_AuditItem(ByVal i As Long) As String
    If i < 0 OrElse i >= auditN Then Return ""
    Return auditItem(i)
End Function

Sub Txt_AuditAdd(ByRef s As String)
    If auditOn = 0 Then Exit Sub
    For i As Long = 0 To auditN - 1
        If auditItem(i) = s Then Exit Sub
    Next
    If auditN <= 255 Then auditItem(auditN) = s: auditN += 1
End Sub

Sub Txt_DrawBox(ByRef cv As Canvas, ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByRef s As String, ByVal face As Long, ByVal size As Long, ByVal col As ULong, ByVal align As Long, ByVal rtl As Long)
    ' too wide: first a slightly smaller size (down to 80 %, never below 11 px), then an ellipsis
    If Txt_Width(s, face, size) > w Then
        Dim As Long sz = size
        While sz > 11 AndAlso sz > size * 8 \ 10 AndAlso Txt_Width(s, face, sz) > w
            sz -= 1
        Wend
        size = sz
    End If
    Dim As String t = Txt_Fit(s, face, size, w)
    ' only texts that are actually visible (inside the clip rectangle) count
    If auditOn AndAlso t <> s AndAlso y + h > cv.cy0 AndAlso y < cv.cy1 AndAlso x + w > cv.cx0 AndAlso x < cv.cx1 Then Txt_AuditAdd("cut: " & s)
    Dim As Long tw = Txt_Width(t, face, size)
    Dim As Long lh = Txt_LineHeight(face, size)
    Dim As Long ty = y + (h - lh) \ 2
    Dim As Long tx
    Dim As Long isR = IIf(rtl < 0, IIf(Bidi_HasRTL(t), 1, 0), rtl)
    Select Case align
    Case ALIGN_CENTER: tx = x + (w - tw) \ 2
    Case ALIGN_LEFT: tx = x
    Case ALIGN_RIGHT: tx = x + w - tw
    Case ALIGN_END: tx = IIf(isR, x, x + w - tw)
    Case Else: tx = IIf(isR, x + w - tw, x)
    End Select
    Txt_Draw(cv, tx, ty, t, face, size, col, rtl)
End Sub

Function Txt_Fit(ByRef s As String, ByVal face As Long, ByVal size As Long, ByVal maxW As Long) As String
    If Txt_Width(s, face, size) <= maxW Then Return s
    Dim As String ell = Utf8_Encode(&h2026)
    Dim As String t = s
    While Len(t) > 0
        ' drop one UTF-8 character from the end
        Dim As Long k = Len(t)
        Do
            k -= 1
        Loop While k > 0 AndAlso (t[k] And &hC0) = &h80
        t = Left(t, k)
        If Txt_Width(RTrim(t) & ell, face, size) <= maxW Then Return RTrim(t) & ell
    Wend
    Return ""
End Function

' ---- blocks ----

Sub Blk_Build(ByRef b As TxtBlock, ByRef s As String, ByVal face As Long, ByVal size As Long, ByVal maxW As Long, ByVal rtl As Long)
    b.src = s: b.face = face: b.size = size: b.maxW = maxW: b.rtl = rtl
    b.n = ParseMarkup(s, b.cps(), b.sty())
    ReDim b.lev(0 To IIf(b.n > 0, b.n - 1, 0))
    ReDim b.lineStart(0 To 15): ReDim b.lineLen(0 To 15): ReDim b.lineBase(0 To 15)
    b.lines = 0
    b.lineH = Txt_LineHeight(face, size)
    Dim As Long ps = 0
    While ps <= b.n
        ' paragraph [ps, pe)
        Dim As Long pe = ps
        While pe < b.n AndAlso b.cps(pe) <> 10: pe += 1: Wend
        Dim As Long pn = pe - ps
        Dim As Long pbase = IIf(rtl, 1, 0)
        If pn > 0 Then
            Dim As Long pc(0 To pn - 1)
            Dim As Long pl(Any)
            For k As Long = 0 To pn - 1: pc(k) = b.cps(ps + k): Next
            pbase = Bidi_Levels(pc(), pn, IIf(rtl < 0, -1, pbase), pl())
            For k As Long = 0 To pn - 1: b.lev(ps + k) = pl(k): Next
        End If
        ' greedy line breaking at spaces
        Dim As Long ls = ps
        Do
            Dim As Single w = 0
            Dim As Long i = ls, lastBreak = -1
            While i < pe
                Dim As Single a = AdvanceOf(face, b.sty(i), b.cps(i), size)
                If b.cps(i) <> 32 AndAlso w + a > maxW AndAlso i > ls Then Exit While
                w += a
                If b.cps(i) = 32 Then lastBreak = i + 1
                i += 1
            Wend
            Dim As Long le = i
            If i < pe AndAlso lastBreak > ls Then le = lastBreak
            ' keep trailing spaces on this line
            While le < pe AndAlso b.cps(le) = 32: le += 1: Wend
            If b.lines > UBound(b.lineStart) Then
                ReDim Preserve b.lineStart(0 To b.lines * 2): ReDim Preserve b.lineLen(0 To b.lines * 2): ReDim Preserve b.lineBase(0 To b.lines * 2)
            End If
            b.lineStart(b.lines) = ls
            b.lineLen(b.lines) = le - ls
            b.lineBase(b.lines) = pbase
            b.lines += 1
            ls = le
        Loop While ls < pe
        ps = pe + 1
    Wend
    b.height = b.lines * b.lineH
End Sub

Sub Blk_Draw(ByRef cv As Canvas, ByRef b As TxtBlock, ByVal x As Long, ByVal y As Long, ByVal col As ULong, ByVal align As Long)
    Dim As Long asc1 = Txt_Ascent(b.face, b.size)
    For L As Long = 0 To b.lines - 1
        Dim As Long ly = y + L * b.lineH
        If ly + b.lineH < cv.cy0 OrElse ly > cv.cy1 Then Continue For
        Dim As Long cnt = b.lineLen(L)
        If cnt <= 0 Then Continue For
        Dim As Long ord(Any)
        Bidi_ReorderLine(b.cps(), b.lev(), b.lineStart(L), cnt, b.lineBase(L), ord())
        ' visible width without trailing spaces
        Dim As Long last = b.lineStart(L) + cnt - 1
        Dim As Single tw = 0
        For i As Long = b.lineStart(L) To last
            tw += AdvanceOf(b.face, b.sty(i), b.cps(i), b.size)
        Next
        Dim As Long j = last
        While j >= b.lineStart(L) AndAlso b.cps(j) = 32
            tw -= AdvanceOf(b.face, b.sty(j), 32, b.size)
            j -= 1
        Wend
        ' trailing spaces sit at the paragraph-direction end after L1
        Dim As Single tx
        Dim As Long isR = b.lineBase(L) And 1
        Select Case align
        Case ALIGN_CENTER: tx = x + (b.maxW - tw) / 2
        Case ALIGN_LEFT: tx = x
        Case ALIGN_RIGHT: tx = x + b.maxW - tw
        Case ALIGN_END: tx = IIf(isR, x, x + b.maxW - tw)
        Case Else: tx = IIf(isR, x + b.maxW - tw, x)
        End Select
        ' in RTL lines the trailing spaces are drawn at the left: skip them
        If isR Then
            Dim As Single sp = 0
            For k As Long = 0 To cnt - 1
                If b.cps(ord(k)) = 32 AndAlso ord(k) > j Then sp += AdvanceOf(b.face, b.sty(ord(k)), 32, b.size) Else Exit For
            Next
            tx -= sp
        End If
        DrawVisual(cv, b.cps(), b.sty(), b.lev(), ord(), cnt, tx, ly + asc1, b.face, b.size, col, 1)
    Next
End Sub

Function Blk_Height(ByRef s As String, ByVal face As Long, ByVal size As Long, ByVal maxW As Long, ByVal rtl As Long) As Long
    Dim As TxtBlock b
    Blk_Build(b, s, face, size, maxW, rtl)
    Return b.height
End Function
