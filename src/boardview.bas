' boardview.bas - chessboard widget and piece rendering
#include once "boardview.bi"
#include once "ui.bi"
#include once "theme.bi"
#include once "text.bi"
#include once "ttf.bi"

' ---------------- pieces ----------------

Type PieceSprite
    key As Long
    size As Long
    fill As UByte Ptr
    lines As UByte Ptr
    stamp As Long
End Type

Const PC_CACHE = 48
Dim Shared As PieceSprite pcCache(0 To PC_CACHE - 1)
Dim Shared As Long pcStamp, pcSet

Sub Pieces_SetSet(ByVal setIdx As Long)
    If setIdx < 0 OrElse setIdx > 3 Then setIdx = 0
    pcSet = setIdx
End Sub

Function Pieces_SetName(ByVal setIdx As Long) As String
    Select Case setIdx
    Case 1: Return "pieces.dejavu"
    Case 2: Return "pieces.freeserif"
    Case 3: Return "pieces.discs"
    End Select
    Return "pieces.noto"
End Function

Private Function SetFont(ByVal s As Long) As Long
    Dim As Long f
    Select Case s
    Case 1: f = Txt_FontByName("DejaVuSans")
    Case 2: f = Txt_FontByName("FreeSerif")
    Case Else: f = Txt_FontByName("NotoSansSymbols2")
    End Select
    If f < 0 Then f = Txt_FontByName("NotoSansSymbols2")
    If f < 0 Then f = Txt_FontByName("DejaVuSans")
    Return f
End Function

' Places a rendered glyph into a size x size mask with the pen at (ox, baseline).
Private Sub PlaceGlyph(ByVal dst As UByte Ptr, ByVal size As Long, ByRef gb As GlyphBitmap, ByVal ox As Long, ByVal baseline As Long)
    If gb.mask = 0 Then Exit Sub
    For yy As Long = 0 To gb.h - 1
        Dim As Long dy = baseline + gb.top + yy
        If dy < 0 OrElse dy >= size Then Continue For
        For xx As Long = 0 To gb.w - 1
            Dim As Long dx = ox + gb.left + xx
            If dx < 0 OrElse dx >= size Then Continue For
            Dim As Long v = gb.mask[yy * gb.w + xx]
            If v > dst[dy * size + dx] Then dst[dy * size + dx] = v
        Next
    Next
End Sub

' marks pixels reachable from the border through mostly empty pixels of m
Private Sub FloodOutside(ByVal m As UByte Ptr, ByVal outside As UByte Ptr, ByVal size As Long)
    Dim As Long n = size * size
    Dim As Long Ptr stk = Allocate((n + 8) * SizeOf(Long))
    Dim As Long sp1 = 0
    For i As Long = 0 To size - 1
        stk[sp1] = i: sp1 += 1
        stk[sp1] = (size - 1) * size + i: sp1 += 1
        stk[sp1] = i * size: sp1 += 1
        stk[sp1] = i * size + size - 1: sp1 += 1
    Next
    While sp1 > 0
        sp1 -= 1
        Dim As Long p = stk[sp1]
        If outside[p] OrElse m[p] >= 110 Then Continue While
        outside[p] = 1
        Dim As Long px1 = p Mod size, py1 = p \ size
        If px1 > 0 AndAlso sp1 < n Then stk[sp1] = p - 1: sp1 += 1
        If px1 < size - 1 AndAlso sp1 < n Then stk[sp1] = p + 1: sp1 += 1
        If py1 > 0 AndAlso sp1 < n Then stk[sp1] = p - size: sp1 += 1
        If py1 < size - 1 AndAlso sp1 < n Then stk[sp1] = p + size: sp1 += 1
    Wend
    Deallocate(stk)
End Sub

Private Function BuildSprite(ByVal setIdx As Long, ByVal pc As Long, ByVal size As Long, ByRef sp As PieceSprite) As Boolean
    Dim As Long fi = SetFont(setIdx)
    If fi < 0 Then Return False
    Dim As TtfFont Ptr f = Txt_Font(fi)
    Dim As Long t = PieceType(pc), c = PieceColor(pc)
    Dim As Long idx = PC_KING - t           ' king 0 .. pawn 5
    Dim As Long giW = Ttf_GlyphIndex(*f, &h2654 + idx), giB = Ttf_GlyphIndex(*f, &h265A + idx)
    Dim As Long giK = Ttf_GlyphIndex(*f, &h265A)
    If giB = 0 OrElse giK = 0 Then Return False
    Dim As Long kx0, ky0, kx1, ky1
    If Not Ttf_GlyphBox(*f, giK, kx0, ky0, kx1, ky1) Then Return False
    Dim As Single px = size * 0.80 / (ky1 - ky0) * f->unitsPerEm
    Dim As Single sc = px / f->unitsPerEm
    Dim As Long baseline = CLng(size / 2 + (ky0 + ky1) / 2 * sc)
    Dim As GlyphBitmap gbB, gbW
    Ttf_Render(*f, giB, px, gbB)
    If giW Then Ttf_Render(*f, giW, px, gbW)
    ' centre horizontally on the black glyph's ink box
    Dim As Long ox = (size - gbB.w) \ 2 - gbB.left
    Dim As Long n = size * size
    Dim As UByte Ptr mb = Callocate(n), mw = Callocate(n)
    PlaceGlyph(mb, size, gbB, ox, baseline)
    If giW Then PlaceGlyph(mw, size, gbW, ox, baseline)
    If gbB.mask Then Deallocate(gbB.mask)
    If gbW.mask Then Deallocate(gbW.mask)
    ' silhouettes: everything not reachable from the border through empty pixels
    Dim As UByte Ptr outside = Callocate(n), outsideW = Callocate(n)
    FloodOutside(mb, outside, size)
    Dim As Long useW = 0
    If c = CLR_WHITE AndAlso giW <> 0 Then
        ' a white piece is filled inside its own outline glyph, if that outline is closed
        FloodOutside(mw, outsideW, size)
        Dim As Long cntB = 0, cntW = 0
        For i As Long = 0 To n - 1
            If outside[i] = 0 Then cntB += 1
            If outsideW[i] = 0 Then cntW += 1
        Next
        If cntW > cntB * 7 \ 10 Then useW = 1
    End If
    Dim As UByte Ptr fillM = Allocate(n), lineM = Allocate(n)
    For i As Long = 0 To n - 1
        Dim As Long sil
        If useW Then
            sil = IIf(outsideW[i], mw[i], 255)
        Else
            sil = IIf(outside[i], mb[i], 255)
        End If
        fillM[i] = sil
        If c = CLR_WHITE Then
            lineM[i] = IIf(giW, mw[i], 0)
        Else
            ' inner details of the black glyph (its holes) drawn in a light colour
            Dim As Long d = IIf(outside[i], 0, 255 - mb[i])
            lineM[i] = d
        End If
    Next
    Deallocate(outside): Deallocate(outsideW): Deallocate(mb): Deallocate(mw)
    sp.fill = fillM
    sp.lines = lineM
    sp.size = size
    Return True
End Function

Private Sub DrawDisc(ByRef cv As Canvas, ByVal pc As Long, ByVal x As Long, ByVal y As Long, ByVal size As Long, ByVal alpha As Long)
    Dim As Long c = PieceColor(pc)
    Dim As ULong fillC = IIf(c = CLR_WHITE, &hFFFAFAF5, &hFF202020)
    Dim As ULong lineC = IIf(c = CLR_WHITE, &hFF202020, &hFFF5F5F0)
    Dim As Single r = size * 0.40
    Cv_FillCircle(cv, x + size / 2, y + size / 2 + size * 0.03, r, Col_Alpha(&hFF000000, alpha \ 4))
    Cv_FillCircle(cv, x + size / 2, y + size / 2, r, Col_Alpha(fillC, alpha))
    Cv_Ring(cv, x + size / 2, y + size / 2, r, size * 0.05, Col_Alpha(lineC, alpha))
    Dim As String L = Piece_Letter(PieceType(pc))
    Txt_DrawBox(cv, x, y, size, size, L, FACE_BOLD, CLng(size * 0.46), Col_Alpha(lineC, alpha), ALIGN_CENTER, 0)
End Sub

Sub Piece_Draw(ByRef cv As Canvas, ByVal pc As Long, ByVal x As Long, ByVal y As Long, ByVal size As Long, ByVal alpha As Long = 255)
    If pc = 0 OrElse size < 4 Then Exit Sub
    If pcSet = 3 Then DrawDisc(cv, pc, x, y, size, alpha): Exit Sub
    Dim As Long key = (pcSet Shl 24) Or (pc Shl 16) Or (size And &hFFFF)
    Dim As Long slot = -1, oldest = 0
    For i As Long = 0 To PC_CACHE - 1
        If pcCache(i).key = key AndAlso pcCache(i).fill <> 0 Then slot = i: Exit For
        If pcCache(i).stamp < pcCache(oldest).stamp Then oldest = i
    Next
    If slot < 0 Then
        slot = oldest
        With pcCache(slot)
            If .fill Then Deallocate(.fill): .fill = 0
            If .lines Then Deallocate(.lines): .lines = 0
            .key = key
        End With
        If Not BuildSprite(pcSet, pc, size, pcCache(slot)) Then
            pcCache(slot).key = 0
            DrawDisc(cv, pc, x, y, size, alpha)
            Exit Sub
        End If
    End If
    pcStamp += 1
    pcCache(slot).stamp = pcStamp
    Dim As Long c = PieceColor(pc)
    Dim As ULong fillC = IIf(c = CLR_WHITE, &hFFFBF8F0, &hFF1C1C1C)
    Dim As ULong lineC = IIf(c = CLR_WHITE, &hFF161616, &hFFE9E6DF)
    ' soft shadow
    Cv_BlitMask(cv, x + size \ 40 + 1, y + size \ 30 + 1, pcCache(slot).fill, size, size, Col_Alpha(&hFF000000, alpha * 50 \ 255))
    Cv_BlitMask(cv, x, y, pcCache(slot).fill, size, size, Col_Alpha(fillC, alpha))
    Cv_BlitMask(cv, x, y, pcCache(slot).lines, size, size, Col_Alpha(lineC, alpha))
End Sub

' ---------------- board ----------------

Sub Bv_Init(ByRef bv As BoardView)
    bv.flipped = 0
    bv.interactive = 1
    bv.sideMask = 3
    bv.sel = -1
    bv.pressSq = -1
    bv.dragging = 0
    bv.promoPending = 0
    bv.lastFrom = -1
    bv.lastTo = -1
    bv.kbSq = 12
    bv.kbActive = 0
    bv.arrowN = 0
    bv.markN = 0
    bv.animFrom = -1
    bv.showLegal = 1
    bv.showLast = 1
    bv.showCoords = 1
    bv.showArrows = 1
    bv.labelSquares = 0
    bv.busy = 0
End Sub

Sub Bv_ClearMarks(ByRef bv As BoardView)
    bv.arrowN = 0
    bv.markN = 0
End Sub

Sub Bv_AddArrow(ByRef bv As BoardView, ByVal from As Long, ByVal dest As Long, ByVal col As ULong)
    If bv.arrowN >= BV_MAXARROWS OrElse from < 0 OrElse dest < 0 Then Exit Sub
    bv.arrFrom(bv.arrowN) = from: bv.arrTo(bv.arrowN) = dest: bv.arrCol(bv.arrowN) = col
    bv.arrowN += 1
End Sub

Sub Bv_AddMark(ByRef bv As BoardView, ByVal sq As Long, ByVal col As ULong, ByVal kind As Long = 0)
    If bv.markN >= BV_MAXMARKS OrElse sq < 0 OrElse sq > 63 Then Exit Sub
    bv.markSq(bv.markN) = sq: bv.markCol(bv.markN) = col: bv.markKind(bv.markN) = kind
    bv.markN += 1
End Sub

Sub Bv_SetLastMove(ByRef bv As BoardView, ByVal from As Long, ByVal dest As Long)
    bv.lastFrom = from
    bv.lastTo = dest
End Sub

Sub Bv_Animate(ByRef bv As BoardView, ByRef m As ChMove, ByVal now As Double)
    bv.animFrom = m.from
    bv.animTo = m.dest
    bv.animPiece = IIf(m.promo <> 0, MakePiece(PieceColor(m.pc), m.promo), m.pc)
    bv.animStart = now
    bv.animDur = 0.16
End Sub

Function Bv_Animating(ByRef bv As BoardView, ByVal now As Double) As Boolean
    Return bv.animFrom >= 0 AndAlso now - bv.animStart < bv.animDur
End Function

Sub Bv_SquareXY(ByRef bv As BoardView, ByVal sq As Long, ByRef sx As Long, ByRef sy As Long)
    Dim As Long f = SqFile(sq), r = SqRank(sq)
    If bv.flipped Then f = 7 - f Else r = 7 - r
    sx = bv.x + f * bv.size \ 8
    sy = bv.y + r * bv.size \ 8
End Sub

Function Bv_SquareAt(ByRef bv As BoardView, ByVal mx As Long, ByVal my As Long) As Long
    If mx < bv.x OrElse my < bv.y OrElse mx >= bv.x + bv.size OrElse my >= bv.y + bv.size Then Return -1
    Dim As Long f = (mx - bv.x) * 8 \ bv.size, r = (my - bv.y) * 8 \ bv.size
    If f > 7 Then f = 7
    If r > 7 Then r = 7
    If bv.flipped Then f = 7 - f Else r = 7 - r
    Return MakeSq(f, r)
End Function

Function Bv_ClickedSquare(ByRef bv As BoardView) As Long
    If gUi.ist->mPressed = 0 OrElse Not Ui_Hover(bv.x, bv.y, bv.size, bv.size) Then Return -1
    Return Bv_SquareAt(bv, gUi.ist->mx, gUi.ist->my)
End Function

Private Function CanMoveFrom(ByRef bv As BoardView, ByRef p As ChPos, ByVal sq As Long) As Boolean
    Dim As Long pc = p.sq(sq)
    If pc = 0 OrElse PieceColor(pc) <> p.side Then Return False
    Return (bv.sideMask And IIf(p.side = CLR_WHITE, 1, 2)) <> 0
End Function

' Returns True and fills outMove when the user completed a legal move.
Function Bv_Frame(ByRef bv As BoardView, ByRef p As ChPos, ByRef outMove As ChMove, ByVal now As Double) As Boolean
    Dim As Canvas Ptr cv = gUi.cv
    bv.size = (bv.size \ 8) * 8
    Dim As Long sqs = bv.size \ 8
    Dim As Long result = 0
    Dim As ChMoveList ml
    If bv.editMode = 0 Then Pos_GenLegal(p, ml) Else ml.count = 0
    Dim As Long canInput = IIf(bv.interactive AndAlso bv.busy = 0 AndAlso gUi.blocked = 0, 1, 0)
    Dim As Long mx = gUi.ist->mx, my = gUi.ist->my
    Dim As Long hoverSq = IIf(Ui_Hover(bv.x, bv.y, bv.size, bv.size), Bv_SquareAt(bv, mx, my), -1)

    ' ---- input
    Dim As Long tryFrom = -1, tryTo = -1
    If canInput Then Ui_Focusable("board")
    If canInput AndAlso bv.promoPending = 0 Then
        If hoverSq >= 0 Then
            If CanMoveFrom(bv, p, hoverSq) OrElse bv.sel >= 0 Then gUi.cursor = CURSOR_HAND
        End If
        If gUi.ist->mPressed AndAlso hoverSq >= 0 Then
            gUi.mouseUsed = 1
            bv.kbActive = 0
            If CBool(bv.sel >= 0 AndAlso hoverSq <> bv.sel) AndAlso Not CanMoveFrom(bv, p, hoverSq) Then
                tryFrom = bv.sel: tryTo = hoverSq
            ElseIf CanMoveFrom(bv, p, hoverSq) Then
                If bv.sel = hoverSq Then
                    bv.pressSq = hoverSq   ' second click on the same piece: may still drag
                Else
                    bv.sel = hoverSq
                    bv.pressSq = hoverSq
                End If
                bv.pressX = mx: bv.pressY = my
            Else
                bv.sel = -1
            End If
        End If
        If bv.pressSq >= 0 AndAlso gUi.ist->mDown AndAlso bv.dragging = 0 Then
            If Abs(mx - bv.pressX) + Abs(my - bv.pressY) > 5 Then bv.dragging = 1
        End If
        If gUi.ist->mReleased Then
            If bv.dragging Then
                Dim As Long dropSq = Bv_SquareAt(bv, mx, my)
                If dropSq >= 0 AndAlso dropSq <> bv.pressSq Then
                    tryFrom = bv.pressSq: tryTo = dropSq
                End If
            End If
            bv.dragging = 0
            bv.pressSq = -1
        End If
        If gUi.ist->rPressed Then bv.sel = -1: bv.dragging = 0: bv.pressSq = -1
        ' keyboard
        If gUi.focus = "board" Then
            For i As Long = 0 To gUi.ist->keyN - 1
                Dim As Long k = gUi.ist->keys(i)
                Dim As Long f = SqFile(bv.kbSq), r = SqRank(bv.kbSq)
                Dim As Long df = 0, dr = 0
                Select Case k
                Case KEY_LEFT: df = -1
                Case KEY_RIGHT: df = 1
                Case KEY_UP: dr = 1
                Case KEY_DOWN: dr = -1
                Case KEY_ENTER, KEY_SPACE
                    If CBool(bv.sel >= 0 AndAlso bv.kbSq <> bv.sel) AndAlso Not CanMoveFrom(bv, p, bv.kbSq) Then
                        tryFrom = bv.sel: tryTo = bv.kbSq
                    ElseIf CanMoveFrom(bv, p, bv.kbSq) Then
                        bv.sel = bv.kbSq
                    Else
                        bv.sel = -1
                    End If
                Case KEY_ESC
                    bv.sel = -1
                End Select
                If df <> 0 OrElse dr <> 0 Then
                    If bv.flipped Then df = -df: dr = -dr
                    f += df: r += dr
                    If f < 0 Then f = 0
                    If f > 7 Then f = 7
                    If r < 0 Then r = 0
                    If r > 7 Then r = 7
                    bv.kbSq = MakeSq(f, r)
                    bv.kbActive = 1
                End If
            Next
        End If
        If tryFrom >= 0 Then
            ' is it legal? (promotion needs a choice)
            Dim As Long isPromo = 0, found = 0
            For i As Long = 0 To ml.count - 1
                If ml.m(i).from = tryFrom AndAlso ml.m(i).dest = tryTo Then
                    found = 1
                    If ml.m(i).promo <> 0 Then isPromo = 1
                    If ml.m(i).promo = 0 Then outMove = ml.m(i)
                End If
            Next
            If found Then
                If isPromo Then
                    If bv.autoQueen Then
                        Pos_FindLegal(p, tryFrom, tryTo, PC_QUEEN, outMove)
                        result = 1
                    Else
                        bv.promoPending = 1: bv.promoFrom = tryFrom: bv.promoTo = tryTo
                    End If
                Else
                    result = 1
                End If
                bv.sel = -1
            Else
                ' illegal target: keep or change the selection
                If CanMoveFrom(bv, p, tryTo) Then bv.sel = tryTo Else bv.sel = -1
                bv.pressSq = -1
            End If
        End If
    End If

    ' ---- drawing
    Dim As Long fr = Ui_S(6)
    Cv_FillRoundRect(*cv, bv.x - fr, bv.y - fr, bv.size + 2 * fr, bv.size + 2 * fr, Ui_S(5), gBoardPal.frame)
    For sq As Long = 0 To 63
        Dim As Long sx, sy
        Bv_SquareXY(bv, sq, sx, sy)
        Dim As Long lightSq = (SqFile(sq) + SqRank(sq)) And 1
        Cv_FillRect(*cv, sx, sy, sqs, sqs, IIf(lightSq, gBoardPal.light, gBoardPal.dark))
    Next
    Dim As Long sqw = bv.size \ 8
    ' last move
    If bv.showLast AndAlso bv.lastFrom >= 0 Then
        Dim As Long sx, sy
        Bv_SquareXY(bv, bv.lastFrom, sx, sy): Cv_FillRect(*cv, sx, sy, sqw, sqw, gBoardPal.lastMove)
        Bv_SquareXY(bv, bv.lastTo, sx, sy): Cv_FillRect(*cv, sx, sy, sqw, sqw, gBoardPal.lastMove)
    End If
    ' marks (fills first)
    For i As Long = 0 To bv.markN - 1
        Dim As Long sx, sy
        Bv_SquareXY(bv, bv.markSq(i), sx, sy)
        Select Case bv.markKind(i)
        Case 0: Cv_FillRect(*cv, sx, sy, sqw, sqw, bv.markCol(i))
        Case 1: Cv_Ring(*cv, sx + sqw / 2, sy + sqw / 2, sqw * 0.46, sqw * 0.08, bv.markCol(i))
        Case 2: Cv_FillCircle(*cv, sx + sqw / 2, sy + sqw / 2, sqw * 0.16, bv.markCol(i))
        End Select
    Next
    ' selection
    If bv.sel >= 0 Then
        Dim As Long sx, sy
        Bv_SquareXY(bv, bv.sel, sx, sy)
        Cv_FillRect(*cv, sx, sy, sqw, sqw, gBoardPal.selected)
    End If
    ' king in check
    If bv.editMode = 0 AndAlso Pos_InCheck(p) Then
        Dim As Long sx, sy
        Bv_SquareXY(bv, p.kingSq(p.side), sx, sy)
        Cv_FillCircle(*cv, sx + sqw / 2, sy + sqw / 2, sqw * 0.5, gBoardPal.check)
    End If
    ' coordinates (always left-to-right, never mirrored)
    If bv.showCoords Then
        Dim As Long cfs = sqw * 22 \ 100
        If cfs < 9 Then cfs = 9
        For i As Long = 0 To 7
            Dim As Long sqFl = MakeSq(i, IIf(bv.flipped, 7, 0))
            Dim As Long sx, sy
            Bv_SquareXY(bv, sqFl, sx, sy)
            Dim As Long lightSq = (SqFile(sqFl) + SqRank(sqFl)) And 1
            Txt_Draw(*cv, sx + sqw - cfs * 7 \ 10 - Ui_S(3), sy + sqw - Txt_LineHeight(FACE_BOLD, cfs), Chr(97 + i), FACE_BOLD, cfs, IIf(lightSq, gBoardPal.coordLight, gBoardPal.coordDark), 0)
            Dim As Long sqRk = MakeSq(IIf(bv.flipped, 7, 0), i)
            Bv_SquareXY(bv, sqRk, sx, sy)
            lightSq = (SqFile(sqRk) + SqRank(sqRk)) And 1
            Txt_Draw(*cv, sx + Ui_S(3), sy + Ui_S(1), Chr(49 + i), FACE_BOLD, cfs, IIf(lightSq, gBoardPal.coordLight, gBoardPal.coordDark), 0)
        Next
    End If
    If bv.labelSquares Then
        For sq As Long = 0 To 63
            Dim As Long sx, sy
            Bv_SquareXY(bv, sq, sx, sy)
            Dim As Long lightSq = (SqFile(sq) + SqRank(sq)) And 1
            Txt_DrawBox(*cv, sx, sy, sqw, sqw, Sq_Name(sq), FACE_REGULAR, sqw * 26 \ 100, Col_Alpha(IIf(lightSq, gBoardPal.coordLight, gBoardPal.coordDark), 200), ALIGN_CENTER, 0)
        Next
    End If
    ' pieces
    Dim As Long animOn = IIf(Bv_Animating(bv, now), 1, 0)
    If animOn Then gUi.anim = 1
    For sq As Long = 0 To 63
        Dim As Long pc = p.sq(sq)
        If pc = 0 Then Continue For
        If animOn AndAlso sq = bv.animTo Then Continue For
        Dim As Long sx, sy
        Bv_SquareXY(bv, sq, sx, sy)
        If bv.dragging AndAlso sq = bv.pressSq Then
            Piece_Draw(*cv, pc, sx, sy, sqw, 90)
        Else
            Piece_Draw(*cv, pc, sx, sy, sqw)
        End If
    Next
    ' legal move indicators for the selected piece
    Dim As Long selFrom = IIf(bv.dragging, bv.pressSq, bv.sel)
    If bv.showLegal AndAlso selFrom >= 0 Then
        For i As Long = 0 To ml.count - 1
            If ml.m(i).from <> selFrom Then Continue For
            If ml.m(i).promo <> 0 AndAlso ml.m(i).promo <> PC_QUEEN Then Continue For
            Dim As Long sx, sy
            Bv_SquareXY(bv, ml.m(i).dest, sx, sy)
            If ml.m(i).flags And MF_CAPTURE Then
                Cv_Ring(*cv, sx + sqw / 2, sy + sqw / 2, sqw * 0.47, sqw * 0.09, gBoardPal.legalDot)
            Else
                Cv_FillCircle(*cv, sx + sqw / 2, sy + sqw / 2, sqw * 0.15, gBoardPal.legalDot)
            End If
        Next
    End If
    ' keyboard cursor
    If gUi.focus = "board" Then
        Dim As Long sx, sy
        Bv_SquareXY(bv, bv.kbSq, sx, sy)
        Cv_Rect(*cv, sx + 1, sy + 1, sqw - 1, sqw - 1, Ui_S(3) + 1, gTheme.focus)
    End If
    ' hover outline while dragging
    If bv.dragging AndAlso hoverSq >= 0 Then
        Dim As Long sx, sy
        Bv_SquareXY(bv, hoverSq, sx, sy)
        Cv_Rect(*cv, sx, sy, sqw, sqw, Ui_S(3) + 1, Col_Alpha(&hFFFFFFFF, 170))
    End If
    ' arrows
    If bv.showArrows Then
        For i As Long = 0 To bv.arrowN - 1
            Dim As Long ax, ay, bx, by
            Bv_SquareXY(bv, bv.arrFrom(i), ax, ay)
            Bv_SquareXY(bv, bv.arrTo(i), bx, by)
            Dim As Single x0 = ax + sqw / 2, y0 = ay + sqw / 2, x1 = bx + sqw / 2, y1 = by + sqw / 2
            Dim As Single dx = x1 - x0, dy = y1 - y0, ln = Sqr(dx * dx + dy * dy)
            If ln > 0 Then
                x0 += dx / ln * sqw * 0.25: y0 += dy / ln * sqw * 0.25
                x1 -= dx / ln * sqw * 0.18: y1 -= dy / ln * sqw * 0.18
                Cv_Arrow(*cv, x0, y0, x1, y1, sqw * 0.16, bv.arrCol(i))
            End If
        Next
    End If
    ' animated piece
    If animOn Then
        Dim As Double t = (now - bv.animStart) / bv.animDur
        t = 1 - (1 - t) * (1 - t)
        Dim As Long ax, ay, bx, by
        Bv_SquareXY(bv, bv.animFrom, ax, ay)
        Bv_SquareXY(bv, bv.animTo, bx, by)
        Piece_Draw(*cv, bv.animPiece, CLng(ax + (bx - ax) * t), CLng(ay + (by - ay) * t), sqw)
    End If
    ' dragged piece follows the mouse
    If bv.dragging AndAlso bv.pressSq >= 0 Then
        Piece_Draw(*cv, p.sq(bv.pressSq), mx - sqw \ 2, my - sqw \ 2, sqw)
        gUi.anim = 1
    End If
    ' promotion picker
    If bv.promoPending Then
        Dim As Long us = p.side
        Dim As Long sx, sy
        Bv_SquareXY(bv, bv.promoTo, sx, sy)
        Dim As Long stepY = IIf(sy < bv.y + bv.size \ 2, sqw, -sqw)
        Cv_FillRect(*cv, bv.x, bv.y, bv.size, bv.size, &h70000000)
        Dim As Long choices(0 To 3) = {PC_QUEEN, PC_KNIGHT, PC_ROOK, PC_BISHOP}
        Dim As Long picked = -1
        For i As Long = 0 To 3
            Dim As Long cy = sy + i * stepY
            Dim As Long hov = IIf(mx >= sx AndAlso mx < sx + sqw AndAlso my >= cy AndAlso my < cy + sqw AndAlso gUi.blocked = 0, 1, 0)
            Cv_FillCircle(*cv, sx + sqw / 2, cy + sqw / 2, sqw * 0.48, IIf(hov, &hFFFFFFFF, &hFFE8E8E8))
            Piece_Draw(*cv, MakePiece(us, choices(i)), sx, cy, sqw)
            If hov Then
                gUi.cursor = CURSOR_HAND
                If gUi.ist->mPressed Then picked = choices(i): gUi.mouseUsed = 1
            End If
        Next
        ' keyboard: q n r b
        If gUi.blocked = 0 Then
            If Ui_KeyPressed(Asc("q")) Then picked = PC_QUEEN
            If Ui_KeyPressed(Asc("n")) Then picked = PC_KNIGHT
            If Ui_KeyPressed(Asc("r")) Then picked = PC_ROOK
            If Ui_KeyPressed(Asc("b")) Then picked = PC_BISHOP
        End If
        If picked > 0 Then
            If Pos_FindLegal(p, bv.promoFrom, bv.promoTo, picked, outMove) Then result = 1
            bv.promoPending = 0
        ElseIf CBool(gUi.ist->mPressed <> 0 AndAlso gUi.mouseUsed = 0) OrElse Ui_KeyPressed(KEY_ESC) OrElse CBool(gUi.ist->rPressed <> 0) Then
            bv.promoPending = 0
        End If
    End If
    Return result <> 0
End Function
