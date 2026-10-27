' ttf.bas - TrueType reader: cmap (formats 4 and 12), hmtx, loca/glyf with
' composite glyphs; outlines are flattened and filled by the gfx rasterizer.
' No hinting and no kerning (documented limitation).
#include once "ttf.bi"
#include once "gfx.bi"

Private Function RU8(ByRef f As TtfFont, ByVal o As Long) As Long
    If o < 0 OrElse o >= f.size Then Return 0
    Return f.dat[o]
End Function

Private Function RU16(ByRef f As TtfFont, ByVal o As Long) As Long
    If o < 0 OrElse o + 1 >= f.size Then Return 0
    Return (CLng(f.dat[o]) Shl 8) Or f.dat[o + 1]
End Function

Private Function RS16(ByRef f As TtfFont, ByVal o As Long) As Long
    Dim As Long v = RU16(f, o)
    If v >= 32768 Then v -= 65536
    Return v
End Function

Private Function RU32(ByRef f As TtfFont, ByVal o As Long) As Long
    If o < 0 OrElse o + 3 >= f.size Then Return 0
    Return (CLng(f.dat[o]) Shl 24) Or (CLng(f.dat[o + 1]) Shl 16) Or (CLng(f.dat[o + 2]) Shl 8) Or f.dat[o + 3]
End Function

Private Function F2Dot14(ByRef f As TtfFont, ByVal o As Long) As Single
    Return RS16(f, o) / 16384.0
End Function

Sub Ttf_Free(ByRef f As TtfFont)
    If f.dat Then Deallocate(f.dat)
    f.dat = 0
    f.size = 0
    f.valid = 0
End Sub

Function Ttf_Load(ByRef f As TtfFont, ByRef path As String) As Boolean
    Ttf_Free(f)
    Dim As Long fh = FreeFile
    If Open(path For Binary Access Read As #fh) <> 0 Then Return False
    Dim As LongInt sz = LOF(fh)
    If sz < 12 OrElse sz > 64 * 1024 * 1024 Then Close #fh: Return False
    f.size = CLng(sz)
    f.dat = Allocate(f.size)
    Get #fh, , *f.dat, f.size
    Close #fh
    f.fileName = path
    Dim As Long numTables = RU16(f, 4)
    Dim As Long oHead = 0, oHhea = 0, oMaxp = 0, oCmapT = 0
    For i As Long = 0 To numTables - 1
        Dim As Long rec = 12 + 16 * i
        Dim As String tg = Chr(RU8(f, rec), RU8(f, rec + 1), RU8(f, rec + 2), RU8(f, rec + 3))
        Dim As Long ofs = RU32(f, rec + 8)
        Select Case tg
        Case "head": oHead = ofs
        Case "hhea": oHhea = ofs
        Case "maxp": oMaxp = ofs
        Case "cmap": oCmapT = ofs
        Case "loca": f.oLoca = ofs
        Case "glyf": f.oGlyf = ofs
        Case "hmtx": f.oHmtx = ofs
        End Select
    Next
    If oHead = 0 OrElse oHhea = 0 OrElse oMaxp = 0 OrElse oCmapT = 0 OrElse f.oLoca = 0 OrElse f.oGlyf = 0 OrElse f.oHmtx = 0 Then
        Ttf_Free(f)
        Return False
    End If
    f.unitsPerEm = RU16(f, oHead + 18)
    f.locFmt = RS16(f, oHead + 50)
    f.ascender = RS16(f, oHhea + 4)
    f.descender = RS16(f, oHhea + 6)
    f.lineGap = RS16(f, oHhea + 8)
    f.numHMetrics = RU16(f, oHhea + 34)
    f.numGlyphs = RU16(f, oMaxp + 4)
    ' choose a Unicode cmap subtable
    Dim As Long nsub = RU16(f, oCmapT + 2), best = 0, bestScore = 0
    For i As Long = 0 To nsub - 1
        Dim As Long rec = oCmapT + 4 + 8 * i
        Dim As Long plat = RU16(f, rec), enc = RU16(f, rec + 2), ofs = oCmapT + RU32(f, rec + 4)
        Dim As Long fmt = RU16(f, ofs), score = 0
        If fmt = 12 AndAlso (plat = 3 AndAlso enc = 10 OrElse plat = 0) Then score = 4
        If fmt = 4 AndAlso plat = 3 AndAlso enc = 1 Then score = 3
        If fmt = 4 AndAlso plat = 0 Then score = 2
        If score > bestScore Then bestScore = score: best = ofs
    Next
    If bestScore = 0 OrElse f.unitsPerEm <= 0 Then Ttf_Free(f): Return False
    f.oCmap = best
    f.cmapFmt = RU16(f, best)
    f.valid = 1
    Return True
End Function

Function Ttf_GlyphIndex(ByRef f As TtfFont, ByVal cp As Long) As Long
    If f.valid = 0 Then Return 0
    Dim As Long o = f.oCmap
    If f.cmapFmt = 12 Then
        Dim As Long ng = RU32(f, o + 12)
        Dim As Long lo = 0, hi = ng - 1
        While lo <= hi
            Dim As Long mid1 = (lo + hi) \ 2
            Dim As Long g = o + 16 + mid1 * 12
            Dim As Long sc = RU32(f, g), ec = RU32(f, g + 4)
            If cp < sc Then
                hi = mid1 - 1
            ElseIf cp > ec Then
                lo = mid1 + 1
            Else
                Return RU32(f, g + 8) + (cp - sc)
            End If
        Wend
        Return 0
    End If
    If cp > &hFFFF Then Return 0
    Dim As Long segX2 = RU16(f, o + 6), segs = segX2 \ 2
    Dim As Long oEnd = o + 14, oStart = o + 16 + segX2, oDelta = o + 16 + 2 * segX2, oRange = o + 16 + 3 * segX2
    Dim As Long lo = 0, hi = segs - 1
    While lo < hi
        Dim As Long mid1 = (lo + hi) \ 2
        If RU16(f, oEnd + 2 * mid1) < cp Then lo = mid1 + 1 Else hi = mid1
    Wend
    Dim As Long i = lo
    If RU16(f, oEnd + 2 * i) < cp Then Return 0
    Dim As Long sc = RU16(f, oStart + 2 * i)
    If sc > cp Then Return 0
    Dim As Long delta = RU16(f, oDelta + 2 * i), ro = RU16(f, oRange + 2 * i)
    If ro = 0 Then Return (cp + delta) And &hFFFF
    Dim As Long g = RU16(f, oRange + 2 * i + ro + 2 * (cp - sc))
    If g = 0 Then Return 0
    Return (g + delta) And &hFFFF
End Function

Function Ttf_AdvanceUnits(ByRef f As TtfFont, ByVal gi As Long) As Long
    If f.valid = 0 Then Return 0
    If gi < f.numHMetrics Then Return RU16(f, f.oHmtx + 4 * gi)
    Return RU16(f, f.oHmtx + 4 * (f.numHMetrics - 1))
End Function

Private Function GlyphOffset(ByRef f As TtfFont, ByVal gi As Long, ByRef length As Long) As Long
    If gi < 0 OrElse gi >= f.numGlyphs Then length = 0: Return 0
    Dim As Long a, b
    If f.locFmt = 0 Then
        a = RU16(f, f.oLoca + 2 * gi) * 2: b = RU16(f, f.oLoca + 2 * gi + 2) * 2
    Else
        a = RU32(f, f.oLoca + 4 * gi): b = RU32(f, f.oLoca + 4 * gi + 4)
    End If
    length = b - a
    Return f.oGlyf + a
End Function

Function Ttf_GlyphBox(ByRef f As TtfFont, ByVal gi As Long, ByRef x0 As Long, ByRef y0 As Long, ByRef x1 As Long, ByRef y1 As Long) As Boolean
    Dim As Long ln
    Dim As Long o = GlyphOffset(f, gi, ln)
    If ln <= 0 Then Return False
    x0 = RS16(f, o + 2): y0 = RS16(f, o + 4): x1 = RS16(f, o + 6): y1 = RS16(f, o + 8)
    Return True
End Function

' ---- outline collection (flattened, in pixel space, y down) ----
Dim Shared As Single olX(Any), olY(Any)
Dim Shared As Long olEnd(Any)     ' index one past the last point of each contour
Dim Shared As Long olN, olC

Private Sub OlPoint(ByVal x As Single, ByVal y As Single)
    If olN > UBound(olX) Then
        ReDim Preserve olX(0 To olN * 2 + 256)
        ReDim Preserve olY(0 To olN * 2 + 256)
    End If
    olX(olN) = x: olY(olN) = y
    olN += 1
End Sub

Private Sub OlEndContour()
    If olC > UBound(olEnd) Then ReDim Preserve olEnd(0 To olC * 2 + 32)
    olEnd(olC) = olN
    olC += 1
End Sub

Private Sub OlQuad(ByVal x0 As Single, ByVal y0 As Single, ByVal cx As Single, ByVal cy As Single, ByVal x1 As Single, ByVal y1 As Single)
    Dim As Single dd = Abs(cx - x0) + Abs(cy - y0) + Abs(x1 - cx) + Abs(y1 - cy)
    Dim As Long n = CLng(dd / 3)
    If n < 2 Then n = 2
    If n > 24 Then n = 24
    For i As Long = 1 To n
        Dim As Single t = i / n, u = 1 - t
        OlPoint(u * u * x0 + 2 * u * t * cx + t * t * x1, u * u * y0 + 2 * u * t * cy + t * t * y1)
    Next
End Sub

' transform: font units -> pixels: X = (a*x + c*y + dx) * sc ; Y = -(b*x + d*y + dy) * sc
Private Sub CollectGlyph(ByRef f As TtfFont, ByVal gi As Long, ByVal ta As Single, ByVal tb As Single, ByVal tc As Single, ByVal td As Single, ByVal tdx As Single, ByVal tdy As Single, ByVal sc As Single, ByVal depth As Long)
    If depth > 8 Then Exit Sub
    Dim As Long ln
    Dim As Long o = GlyphOffset(f, gi, ln)
    If ln <= 0 Then Exit Sub
    Dim As Long nc = RS16(f, o)
    If nc >= 0 Then
        Dim As Long p = o + 10
        Dim As Long ends(Any)
        If nc = 0 Then Exit Sub
        ReDim ends(0 To nc - 1)
        For i As Long = 0 To nc - 1
            ends(i) = RU16(f, p): p += 2
        Next
        Dim As Long npts = ends(nc - 1) + 1
        If npts <= 0 OrElse npts > 20000 Then Exit Sub
        Dim As Long instrLen = RU16(f, p)
        p += 2 + instrLen
        Dim As UByte flg(0 To npts - 1)
        Dim As Long i = 0
        While i < npts
            Dim As Long fl = RU8(f, p): p += 1
            flg(i) = fl: i += 1
            If fl And 8 Then
                Dim As Long rep = RU8(f, p): p += 1
                While rep > 0 AndAlso i < npts
                    flg(i) = fl: i += 1: rep -= 1
                Wend
            End If
        Wend
        Dim As Single xs(0 To npts - 1), ys(0 To npts - 1)
        Dim As Long v = 0
        For i = 0 To npts - 1
            If flg(i) And 2 Then
                Dim As Long dx = RU8(f, p): p += 1
                If flg(i) And 16 Then v += dx Else v -= dx
            ElseIf (flg(i) And 16) = 0 Then
                v += RS16(f, p): p += 2
            End If
            xs(i) = v
        Next
        v = 0
        For i = 0 To npts - 1
            If flg(i) And 4 Then
                Dim As Long dy = RU8(f, p): p += 1
                If flg(i) And 32 Then v += dy Else v -= dy
            ElseIf (flg(i) And 32) = 0 Then
                v += RS16(f, p): p += 2
            End If
            ys(i) = v
        Next
        ' transform to pixel space
        For i = 0 To npts - 1
            Dim As Single x = xs(i), y = ys(i)
            xs(i) = (ta * x + tc * y + tdx) * sc
            ys(i) = -(tb * x + td * y + tdy) * sc
        Next
        Dim As Long st = 0
        For c As Long = 0 To nc - 1
            Dim As Long en = ends(c)
            Dim As Long cnt = en - st + 1
            If cnt >= 2 Then
                ' find a starting on-curve point
                Dim As Long first = -1
                For k As Long = 0 To cnt - 1
                    If flg(st + k) And 1 Then first = k: Exit For
                Next
                Dim As Single sx, sy
                If first < 0 Then
                    sx = (xs(st) + xs(st + 1)) / 2: sy = (ys(st) + ys(st + 1)) / 2
                    first = 0
                    ' the start is the implied midpoint between point 0 and 1; walk from point 1
                    OlPoint(sx, sy)
                    Dim As Single px1 = sx, py1 = sy
                    Dim As Long hasCtl = 0
                    Dim As Single cxx, cyy
                    For k As Long = 1 To cnt
                        Dim As Long idx = st + (k Mod cnt)
                        ' all points are off-curve here
                        If hasCtl Then
                            Dim As Single mx = (cxx + xs(idx)) / 2, my = (cyy + ys(idx)) / 2
                            OlQuad(px1, py1, cxx, cyy, mx, my)
                            px1 = mx: py1 = my
                        End If
                        cxx = xs(idx): cyy = ys(idx): hasCtl = 1
                    Next
                    OlQuad(px1, py1, cxx, cyy, sx, sy)
                    OlEndContour()
                Else
                    sx = xs(st + first): sy = ys(st + first)
                    OlPoint(sx, sy)
                    Dim As Single px1 = sx, py1 = sy
                    Dim As Long hasCtl = 0
                    Dim As Single cxx, cyy
                    For k As Long = 1 To cnt
                        Dim As Long idx = st + ((first + k) Mod cnt)
                        If flg(idx) And 1 Then
                            If hasCtl Then
                                OlQuad(px1, py1, cxx, cyy, xs(idx), ys(idx))
                                hasCtl = 0
                            Else
                                OlPoint(xs(idx), ys(idx))
                            End If
                            px1 = xs(idx): py1 = ys(idx)
                        Else
                            If hasCtl Then
                                Dim As Single mx = (cxx + xs(idx)) / 2, my = (cyy + ys(idx)) / 2
                                OlQuad(px1, py1, cxx, cyy, mx, my)
                                px1 = mx: py1 = my
                            End If
                            cxx = xs(idx): cyy = ys(idx): hasCtl = 1
                        End If
                    Next
                    If hasCtl Then OlQuad(px1, py1, cxx, cyy, sx, sy)
                    OlEndContour()
                End If
            End If
            st = en + 1
        Next
    Else
        ' composite glyph
        Dim As Long p = o + 10
        Dim As Long more = 1
        While more
            Dim As Long fl = RU16(f, p), cg = RU16(f, p + 2)
            p += 4
            Dim As Single dx = 0, dy = 0
            If fl And 1 Then
                If fl And 2 Then dx = RS16(f, p): dy = RS16(f, p + 2)
                p += 4
            Else
                If fl And 2 Then
                    Dim As Long b1 = RU8(f, p), b2 = RU8(f, p + 1)
                    If b1 >= 128 Then b1 -= 256
                    If b2 >= 128 Then b2 -= 256
                    dx = b1: dy = b2
                End If
                p += 2
            End If
            Dim As Single a = 1, b = 0, c = 0, d = 1
            If fl And 8 Then
                a = F2Dot14(f, p): d = a: p += 2
            ElseIf fl And &h40 Then
                a = F2Dot14(f, p): d = F2Dot14(f, p + 2): p += 4
            ElseIf fl And &h80 Then
                a = F2Dot14(f, p): b = F2Dot14(f, p + 2): c = F2Dot14(f, p + 4): d = F2Dot14(f, p + 6): p += 8
            End If
            ' combine: child (a b c d dx dy) then parent transform
            Dim As Single na = ta * a + tc * b, nb = tb * a + td * b
            Dim As Single nc2 = ta * c + tc * d, nd = tb * c + td * d
            Dim As Single ndx = ta * dx + tc * dy + tdx, ndy = tb * dx + td * dy + tdy
            CollectGlyph(f, cg, na, nb, nc2, nd, ndx, ndy, sc, depth + 1)
            more = fl And &h20
        Wend
    End If
End Sub

Dim Shared As Raster ttfRas

Function Ttf_Render(ByRef f As TtfFont, ByVal gi As Long, ByVal px As Single, ByRef gb As GlyphBitmap) As Boolean
    gb.w = 0: gb.h = 0: gb.mask = 0: gb.left = 0: gb.top = 0
    If f.valid = 0 Then Return False
    Dim As Single sc = px / f.unitsPerEm
    gb.advance = Ttf_AdvanceUnits(f, gi) * sc
    olN = 0: olC = 0
    CollectGlyph(f, gi, 1, 0, 0, 1, 0, 0, sc, 0)
    If olN < 3 Then Return True
    Dim As Single mnx = olX(0), mxx = olX(0), mny = olY(0), mxy = olY(0)
    For i As Long = 1 To olN - 1
        If olX(i) < mnx Then mnx = olX(i)
        If olX(i) > mxx Then mxx = olX(i)
        If olY(i) < mny Then mny = olY(i)
        If olY(i) > mxy Then mxy = olY(i)
    Next
    Dim As Long bx0 = Int(mnx), by0 = Int(mny)
    Dim As Long bw = -Int(-mxx) - bx0 + 1, bh = -Int(-mxy) - by0 + 1
    If bw <= 0 OrElse bh <= 0 OrElse bw > 4096 OrElse bh > 4096 Then Return True
    Ras_Begin(ttfRas, bw, bh)
    Dim As Long st = 0
    For c As Long = 0 To olC - 1
        Dim As Long en = olEnd(c)
        For i As Long = st To en - 1
            Dim As Long j = i + 1
            If j >= en Then j = st
            Ras_Line(ttfRas, olX(i) - bx0, olY(i) - by0, olX(j) - bx0, olY(j) - by0)
        Next
        st = en
    Next
    gb.mask = Allocate(bw * bh)
    Ras_End(ttfRas, gb.mask)
    gb.w = bw: gb.h = bh
    gb.left = bx0
    gb.top = by0
    Return True
End Function
