' rules.bas - chess rules (FIDE Laws of Chess, standard chess; see docs/RULES.md)
#include once "rules.bi"

Dim Shared As Long knN(0 To 63), knT(0 To 63, 0 To 7)
Dim Shared As Long kgN(0 To 63), kgT(0 To 63, 0 To 7)
' rays: directions 0..3 are orthogonal (rook), 4..7 diagonal (bishop)
Dim Shared As Long rayN(0 To 63, 0 To 7), rayT(0 To 63, 0 To 7, 0 To 6)
Dim Shared As Long castleMask(0 To 63)
Dim Shared As ULongInt zPiece(0 To 15, 0 To 63), zSide, zCastle(0 To 15), zEp(0 To 7)
Dim Shared As Long chInitDone

Private Function XorShift(ByRef st As ULongInt) As ULongInt
    st Xor= st Shl 13
    st Xor= st Shr 7
    st Xor= st Shl 17
    Return st
End Function

Sub Ch_Init()
    If chInitDone Then Exit Sub
    chInitDone = 1
    Dim As Long kdf(0 To 7) = {1, 2, 2, 1, -1, -2, -2, -1}
    Dim As Long kdr(0 To 7) = {2, 1, -1, -2, -2, -1, 1, 2}
    Dim As Long gdf(0 To 7) = {1, -1, 0, 0, 1, 1, -1, -1}
    Dim As Long gdr(0 To 7) = {0, 0, 1, -1, 1, -1, 1, -1}
    For s As Long = 0 To 63
        Dim As Long f = SqFile(s), r = SqRank(s)
        knN(s) = 0: kgN(s) = 0
        For i As Long = 0 To 7
            Dim As Long nf = f + kdf(i), nr = r + kdr(i)
            If nf >= 0 AndAlso nf < 8 AndAlso nr >= 0 AndAlso nr < 8 Then
                knT(s, knN(s)) = MakeSq(nf, nr): knN(s) += 1
            End If
            nf = f + gdf(i): nr = r + gdr(i)
            If nf >= 0 AndAlso nf < 8 AndAlso nr >= 0 AndAlso nr < 8 Then
                kgT(s, kgN(s)) = MakeSq(nf, nr): kgN(s) += 1
            End If
            ' ray in direction i
            rayN(s, i) = 0
            nf = f + gdf(i): nr = r + gdr(i)
            While nf >= 0 AndAlso nf < 8 AndAlso nr >= 0 AndAlso nr < 8
                rayT(s, i, rayN(s, i)) = MakeSq(nf, nr): rayN(s, i) += 1
                nf += gdf(i): nr += gdr(i)
            Wend
        Next
        castleMask(s) = 15
    Next
    castleMask(0) = 15 And Not CASTLE_WQ
    castleMask(7) = 15 And Not CASTLE_WK
    castleMask(4) = 15 And Not (CASTLE_WK Or CASTLE_WQ)
    castleMask(56) = 15 And Not CASTLE_BQ
    castleMask(63) = 15 And Not CASTLE_BK
    castleMask(60) = 15 And Not (CASTLE_BK Or CASTLE_BQ)
    Dim As ULongInt st = &h9E3779B97F4A7C15ull
    For pc As Long = 0 To 15
        For s As Long = 0 To 63
            zPiece(pc, s) = XorShift(st)
        Next
    Next
    zSide = XorShift(st)
    For i As Long = 0 To 15: zCastle(i) = XorShift(st): Next
    For i As Long = 0 To 7: zEp(i) = XorShift(st): Next
End Sub

Sub Pos_Clear(ByRef p As ChPos)
    For i As Long = 0 To 63: p.sq(i) = 0: Next
    p.side = CLR_WHITE
    p.castle = 0
    p.ep = -1
    p.halfmove = 0
    p.fullmove = 1
    p.kingSq(0) = -1
    p.kingSq(1) = -1
End Sub

Sub Pos_SetStart(ByRef p As ChPos)
    Dim As String e
    Pos_FromFEN(p, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", e)
End Sub

Function Sq_Name(ByVal s As Long) As String
    If s < 0 OrElse s > 63 Then Return "-"
    Return Chr(97 + SqFile(s), 49 + SqRank(s))
End Function

Function Sq_Parse(ByRef s As String) As Long
    If Len(s) < 2 Then Return -1
    Dim As Long f = s[0] - 97, r = s[1] - 49
    If f < 0 OrElse f > 7 OrElse r < 0 OrElse r > 7 Then Return -1
    Return MakeSq(f, r)
End Function

Function Piece_Letter(ByVal t As Long) As String
    Select Case t
    Case PC_PAWN: Return "P"
    Case PC_KNIGHT: Return "N"
    Case PC_BISHOP: Return "B"
    Case PC_ROOK: Return "R"
    Case PC_QUEEN: Return "Q"
    Case PC_KING: Return "K"
    End Select
    Return ""
End Function

Function Piece_Value(ByVal t As Long) As Long
    Select Case t
    Case PC_PAWN: Return 1
    Case PC_KNIGHT, PC_BISHOP: Return 3
    Case PC_ROOK: Return 5
    Case PC_QUEEN: Return 9
    End Select
    Return 0
End Function

Private Function LetterToType(ByVal c As Long) As Long
    Select Case c
    Case Asc("p"), Asc("P"): Return PC_PAWN
    Case Asc("n"), Asc("N"): Return PC_KNIGHT
    Case Asc("b"), Asc("B"): Return PC_BISHOP
    Case Asc("r"), Asc("R"): Return PC_ROOK
    Case Asc("q"), Asc("Q"): Return PC_QUEEN
    Case Asc("k"), Asc("K"): Return PC_KING
    End Select
    Return 0
End Function

' Splits s on spaces (multiple spaces collapse)
Private Function SplitWords(ByRef s As String, w() As String) As Long
    Dim As Long n = 0, i = 0, L = Len(s)
    ReDim w(0 To 7)
    While i < L
        While i < L AndAlso (s[i] = 32 OrElse s[i] = 9): i += 1: Wend
        If i >= L Then Exit While
        Dim As Long j = i
        While j < L AndAlso s[j] <> 32 AndAlso s[j] <> 9: j += 1: Wend
        If n > UBound(w) Then ReDim Preserve w(0 To n + 8)
        w(n) = Mid(s, i + 1, j - i)
        n += 1
        i = j
    Wend
    Return n
End Function

Function Pos_FromFEN(ByRef p As ChPos, ByRef fen As String, ByRef errKey As String) As Boolean
    Ch_Init()
    Dim As ChPos q
    Pos_Clear(q)
    Dim As String w()
    Dim As Long n = SplitWords(Trim(fen), w())
    errKey = ""
    If n < 1 Then errKey = "fen.err.empty": Return False
    ' 1. placement
    Dim As Long r = 7, f = 0
    Dim As String pl = w(0)
    For i As Long = 0 To Len(pl) - 1
        Dim As Long c = pl[i]
        If c = Asc("/") Then
            If f <> 8 Then errKey = "fen.err.rank": Return False
            r -= 1: f = 0
            If r < 0 Then errKey = "fen.err.rank": Return False
        ElseIf c >= Asc("1") AndAlso c <= Asc("8") Then
            f += c - Asc("0")
            If f > 8 Then errKey = "fen.err.rank": Return False
        Else
            Dim As Long t = LetterToType(c)
            If t = 0 Then errKey = "fen.err.char": Return False
            If f > 7 Then errKey = "fen.err.rank": Return False
            Dim As Long clr = IIf(c >= Asc("a"), CLR_BLACK, CLR_WHITE)
            q.sq(MakeSq(f, r)) = MakePiece(clr, t)
            f += 1
        End If
    Next
    If r <> 0 OrElse f <> 8 Then errKey = "fen.err.rank": Return False
    ' 2. side to move
    If n >= 2 Then
        If w(1) = "w" Then
            q.side = CLR_WHITE
        ElseIf w(1) = "b" Then
            q.side = CLR_BLACK
        Else
            errKey = "fen.err.side": Return False
        End If
    End If
    ' 3. castling
    If n >= 3 AndAlso w(2) <> "-" Then
        For i As Long = 0 To Len(w(2)) - 1
            Select Case w(2)[i]
            Case Asc("K"): q.castle Or= CASTLE_WK
            Case Asc("Q"): q.castle Or= CASTLE_WQ
            Case Asc("k"): q.castle Or= CASTLE_BK
            Case Asc("q"): q.castle Or= CASTLE_BQ
            Case Else: errKey = "fen.err.castle": Return False
            End Select
        Next
    End If
    ' 4. en passant
    If n >= 4 AndAlso w(3) <> "-" Then
        q.ep = Sq_Parse(w(3))
        If q.ep < 0 OrElse Len(w(3)) <> 2 Then errKey = "fen.err.ep": Return False
    End If
    ' 5./6. counters
    If n >= 5 Then
        If Len(w(4)) = 0 OrElse Str(ValInt(w(4))) <> w(4) OrElse ValInt(w(4)) < 0 Then errKey = "fen.err.counter": Return False
        q.halfmove = ValInt(w(4))
    End If
    If n >= 6 Then
        If Len(w(5)) = 0 OrElse Str(ValInt(w(5))) <> w(5) OrElse ValInt(w(5)) < 1 Then errKey = "fen.err.counter": Return False
        q.fullmove = ValInt(w(5))
    End If
    If n > 6 Then errKey = "fen.err.extra": Return False
    For s As Long = 0 To 63
        If PieceType(q.sq(s)) = PC_KING Then q.kingSq(PieceColor(q.sq(s))) = s
    Next
    If Not Pos_Validate(q, errKey) Then Return False
    p = q
    Return True
End Function

' Checks that a position is legal enough to play from. Returns an i18n key in errKey.
Function Pos_Validate(ByRef p As ChPos, ByRef errKey As String) As Boolean
    Ch_Init()
    Dim As Long kings(0 To 1), pawns(0 To 1), pieces(0 To 1)
    Dim As Long extra(0 To 1)  ' pieces beyond the starting set (only possible by promotion)
    Dim As Long cnt(0 To 1, 0 To 6)
    For s As Long = 0 To 63
        Dim As Long pc = p.sq(s)
        If pc <> 0 Then
            Dim As Long t = PieceType(pc), c = PieceColor(pc)
            If t < PC_PAWN OrElse t > PC_KING OrElse (pc And &hF0) <> 0 Then errKey = "fen.err.char": Return False
            cnt(c, t) += 1
            If t = PC_KING Then kings(c) += 1: p.kingSq(c) = s
            If t = PC_PAWN Then
                pawns(c) += 1
                If SqRank(s) = 0 OrElse SqRank(s) = 7 Then errKey = "fen.err.pawnrank": Return False
            End If
            pieces(c) += 1
        End If
    Next
    If kings(0) <> 1 OrElse kings(1) <> 1 Then errKey = "fen.err.kings": Return False
    For c As Long = 0 To 1
        If pawns(c) > 8 Then errKey = "fen.err.toomany": Return False
        extra(c) = 0
        If cnt(c, PC_QUEEN) > 1 Then extra(c) += cnt(c, PC_QUEEN) - 1
        If cnt(c, PC_ROOK) > 2 Then extra(c) += cnt(c, PC_ROOK) - 2
        If cnt(c, PC_BISHOP) > 2 Then extra(c) += cnt(c, PC_BISHOP) - 2
        If cnt(c, PC_KNIGHT) > 2 Then extra(c) += cnt(c, PC_KNIGHT) - 2
        If extra(c) > 8 - pawns(c) Then errKey = "fen.err.toomany": Return False
    Next
    ' kings adjacent
    Dim As Long k0 = p.kingSq(0), k1 = p.kingSq(1)
    If Abs(SqFile(k0) - SqFile(k1)) <= 1 AndAlso Abs(SqRank(k0) - SqRank(k1)) <= 1 Then errKey = "fen.err.kingsadj": Return False
    ' side not to move must not be in check
    If Pos_Attacked(p, p.kingSq(1 - p.side), p.side) Then errKey = "fen.err.check": Return False
    ' castling rights need king and rook on original squares
    If (p.castle And CASTLE_WK) AndAlso (p.sq(4) <> MakePiece(0, PC_KING) OrElse p.sq(7) <> MakePiece(0, PC_ROOK)) Then errKey = "fen.err.castle": Return False
    If (p.castle And CASTLE_WQ) AndAlso (p.sq(4) <> MakePiece(0, PC_KING) OrElse p.sq(0) <> MakePiece(0, PC_ROOK)) Then errKey = "fen.err.castle": Return False
    If (p.castle And CASTLE_BK) AndAlso (p.sq(60) <> MakePiece(1, PC_KING) OrElse p.sq(63) <> MakePiece(1, PC_ROOK)) Then errKey = "fen.err.castle": Return False
    If (p.castle And CASTLE_BQ) AndAlso (p.sq(60) <> MakePiece(1, PC_KING) OrElse p.sq(56) <> MakePiece(1, PC_ROOK)) Then errKey = "fen.err.castle": Return False
    ' en passant square: must be behind a pawn that just made a double step
    If p.ep >= 0 Then
        Dim As Long epr = SqRank(p.ep)
        If p.side = CLR_WHITE Then
            If epr <> 5 OrElse p.sq(p.ep - 8) <> MakePiece(1, PC_PAWN) OrElse p.sq(p.ep) <> 0 OrElse p.sq(p.ep + 8) <> 0 Then errKey = "fen.err.ep": Return False
        Else
            If epr <> 2 OrElse p.sq(p.ep + 8) <> MakePiece(0, PC_PAWN) OrElse p.sq(p.ep) <> 0 OrElse p.sq(p.ep - 8) <> 0 Then errKey = "fen.err.ep": Return False
        End If
    End If
    If p.halfmove < 0 OrElse p.fullmove < 1 Then errKey = "fen.err.counter": Return False
    errKey = ""
    Return True
End Function

Function Pos_ToFEN(ByRef p As ChPos) As String
    Dim As String s
    For r As Long = 7 To 0 Step -1
        Dim As Long empty = 0
        For f As Long = 0 To 7
            Dim As Long pc = p.sq(MakeSq(f, r))
            If pc = 0 Then
                empty += 1
            Else
                If empty Then s &= Chr(48 + empty): empty = 0
                Dim As String L = Piece_Letter(PieceType(pc))
                If PieceColor(pc) = CLR_BLACK Then L = LCase(L)
                s &= L
            End If
        Next
        If empty Then s &= Chr(48 + empty)
        If r > 0 Then s &= "/"
    Next
    s &= IIf(p.side = CLR_WHITE, " w ", " b ")
    Dim As String c
    If p.castle And CASTLE_WK Then c &= "K"
    If p.castle And CASTLE_WQ Then c &= "Q"
    If p.castle And CASTLE_BK Then c &= "k"
    If p.castle And CASTLE_BQ Then c &= "q"
    If c = "" Then c = "-"
    s &= c & " " & Sq_Name(p.ep) & " " & p.halfmove & " " & p.fullmove
    Return s
End Function

Function Pos_Attacked(ByRef p As ChPos, ByVal s As Long, ByVal byColor As Long) As Boolean
    Dim As Long f = SqFile(s), r = SqRank(s)
    ' pawns
    Dim As Long pr = IIf(byColor = CLR_WHITE, r - 1, r + 1)
    If pr >= 0 AndAlso pr < 8 Then
        Dim As Long pp = MakePiece(byColor, PC_PAWN)
        If f > 0 AndAlso p.sq(MakeSq(f - 1, pr)) = pp Then Return True
        If f < 7 AndAlso p.sq(MakeSq(f + 1, pr)) = pp Then Return True
    End If
    Dim As Long kn = MakePiece(byColor, PC_KNIGHT)
    For i As Long = 0 To knN(s) - 1
        If p.sq(knT(s, i)) = kn Then Return True
    Next
    Dim As Long kg = MakePiece(byColor, PC_KING)
    For i As Long = 0 To kgN(s) - 1
        If p.sq(kgT(s, i)) = kg Then Return True
    Next
    Dim As Long rk = MakePiece(byColor, PC_ROOK), bs = MakePiece(byColor, PC_BISHOP), qn = MakePiece(byColor, PC_QUEEN)
    For d As Long = 0 To 7
        For i As Long = 0 To rayN(s, d) - 1
            Dim As Long pc = p.sq(rayT(s, d, i))
            If pc <> 0 Then
                If pc = qn Then Return True
                If d < 4 Then
                    If pc = rk Then Return True
                Else
                    If pc = bs Then Return True
                End If
                Exit For
            End If
        Next
    Next
    Return False
End Function

Function Pos_InCheck(ByRef p As ChPos) As Boolean
    Return Pos_Attacked(p, p.kingSq(p.side), 1 - p.side)
End Function

Private Sub AddMv(ByRef ml As ChMoveList, ByVal from As Long, ByVal dest As Long, ByVal promo As Long, ByVal flags As Long, ByVal pc As Long, ByVal cap As Long)
    If ml.count > 255 Then Exit Sub
    With ml.m(ml.count)
        .from = from: .dest = dest: .promo = promo: .flags = flags: .pc = pc: .cap = cap
    End With
    ml.count += 1
End Sub

Private Sub AddPawnMv(ByRef ml As ChMoveList, ByVal from As Long, ByVal dest As Long, ByVal flags As Long, ByVal pc As Long, ByVal cap As Long)
    Dim As Long dr = SqRank(dest)
    If dr = 0 OrElse dr = 7 Then
        AddMv(ml, from, dest, PC_QUEEN, flags Or MF_PROMO, pc, cap)
        AddMv(ml, from, dest, PC_ROOK, flags Or MF_PROMO, pc, cap)
        AddMv(ml, from, dest, PC_BISHOP, flags Or MF_PROMO, pc, cap)
        AddMv(ml, from, dest, PC_KNIGHT, flags Or MF_PROMO, pc, cap)
    Else
        AddMv(ml, from, dest, 0, flags, pc, cap)
    End If
End Sub

Sub Pos_GenPseudo(ByRef p As ChPos, ByRef ml As ChMoveList)
    ml.count = 0
    Dim As Long us = p.side, them = 1 - p.side
    For s As Long = 0 To 63
        Dim As Long pc = p.sq(s)
        If pc = 0 OrElse PieceColor(pc) <> us Then Continue For
        Dim As Long t = PieceType(pc)
        Select Case t
        Case PC_PAWN
            Dim As Long fwd = IIf(us = CLR_WHITE, 8, -8)
            Dim As Long startR = IIf(us = CLR_WHITE, 1, 6)
            Dim As Long f = SqFile(s), d1 = s + fwd
            If d1 >= 0 AndAlso d1 < 64 AndAlso p.sq(d1) = 0 Then
                AddPawnMv(ml, s, d1, 0, pc, 0)
                If SqRank(s) = startR AndAlso p.sq(d1 + fwd) = 0 Then AddMv(ml, s, d1 + fwd, 0, MF_DOUBLE, pc, 0)
            End If
            For df As Long = -1 To 1 Step 2
                Dim As Long nf = f + df
                If nf < 0 OrElse nf > 7 OrElse d1 < 0 OrElse d1 > 63 Then Continue For
                Dim As Long dd = MakeSq(nf, SqRank(d1))
                Dim As Long tp = p.sq(dd)
                If tp <> 0 AndAlso PieceColor(tp) = them Then
                    AddPawnMv(ml, s, dd, MF_CAPTURE, pc, tp)
                ElseIf dd = p.ep AndAlso tp = 0 Then
                    AddMv(ml, s, dd, 0, MF_CAPTURE Or MF_EP, pc, MakePiece(them, PC_PAWN))
                End If
            Next
        Case PC_KNIGHT
            For i As Long = 0 To knN(s) - 1
                Dim As Long dd = knT(s, i), tp = p.sq(dd)
                If tp = 0 Then
                    AddMv(ml, s, dd, 0, 0, pc, 0)
                ElseIf PieceColor(tp) = them Then
                    AddMv(ml, s, dd, 0, MF_CAPTURE, pc, tp)
                End If
            Next
        Case PC_KING
            For i As Long = 0 To kgN(s) - 1
                Dim As Long dd = kgT(s, i), tp = p.sq(dd)
                If tp = 0 Then
                    AddMv(ml, s, dd, 0, 0, pc, 0)
                ElseIf PieceColor(tp) = them Then
                    AddMv(ml, s, dd, 0, MF_CAPTURE, pc, tp)
                End If
            Next
            ' castling (king and rook on original squares, path empty, no attacked transit square)
            Dim As Long home = IIf(us = CLR_WHITE, 4, 60)
            If s = home AndAlso (p.castle And IIf(us = CLR_WHITE, CASTLE_WK Or CASTLE_WQ, CASTLE_BK Or CASTLE_BQ)) Then
                Dim As Long rook = MakePiece(us, PC_ROOK)
                If (p.castle And IIf(us = CLR_WHITE, CASTLE_WK, CASTLE_BK)) AndAlso p.sq(home + 1) = 0 AndAlso p.sq(home + 2) = 0 AndAlso p.sq(home + 3) = rook Then
                    If Not Pos_Attacked(p, home, them) AndAlso Not Pos_Attacked(p, home + 1, them) AndAlso Not Pos_Attacked(p, home + 2, them) Then
                        AddMv(ml, home, home + 2, 0, MF_CASTLE, pc, 0)
                    End If
                End If
                If (p.castle And IIf(us = CLR_WHITE, CASTLE_WQ, CASTLE_BQ)) AndAlso p.sq(home - 1) = 0 AndAlso p.sq(home - 2) = 0 AndAlso p.sq(home - 3) = 0 AndAlso p.sq(home - 4) = rook Then
                    If Not Pos_Attacked(p, home, them) AndAlso Not Pos_Attacked(p, home - 1, them) AndAlso Not Pos_Attacked(p, home - 2, them) Then
                        AddMv(ml, home, home - 2, 0, MF_CASTLE, pc, 0)
                    End If
                End If
            End If
        Case Else
            Dim As Long d0 = IIf(t = PC_BISHOP, 4, 0), d9 = IIf(t = PC_ROOK, 3, 7)
            For d As Long = d0 To d9
                For i As Long = 0 To rayN(s, d) - 1
                    Dim As Long dd = rayT(s, d, i), tp = p.sq(dd)
                    If tp = 0 Then
                        AddMv(ml, s, dd, 0, 0, pc, 0)
                    Else
                        If PieceColor(tp) = them Then AddMv(ml, s, dd, 0, MF_CAPTURE, pc, tp)
                        Exit For
                    End If
                Next
            Next
        End Select
    Next
End Sub

Sub Pos_MakeMove(ByRef p As ChPos, ByRef m As ChMove)
    Dim As Long us = p.side
    Dim As Long pc = p.sq(m.from)
    p.sq(m.dest) = pc
    p.sq(m.from) = 0
    If m.flags And MF_EP Then
        p.sq(IIf(us = CLR_WHITE, m.dest - 8, m.dest + 8)) = 0
    End If
    If m.promo <> 0 Then p.sq(m.dest) = MakePiece(us, m.promo)
    If m.flags And MF_CASTLE Then
        Select Case m.dest
        Case 6: p.sq(5) = p.sq(7): p.sq(7) = 0
        Case 2: p.sq(3) = p.sq(0): p.sq(0) = 0
        Case 62: p.sq(61) = p.sq(63): p.sq(63) = 0
        Case 58: p.sq(59) = p.sq(56): p.sq(56) = 0
        End Select
    End If
    If PieceType(pc) = PC_KING Then p.kingSq(us) = m.dest
    p.castle = p.castle And castleMask(m.from) And castleMask(m.dest)
    p.ep = -1
    If m.flags And MF_DOUBLE Then p.ep = (m.from + m.dest) \ 2
    If PieceType(pc) = PC_PAWN OrElse (m.flags And MF_CAPTURE) <> 0 Then
        p.halfmove = 0
    Else
        p.halfmove += 1
    End If
    If us = CLR_BLACK Then p.fullmove += 1
    p.side = 1 - us
End Sub

Sub Pos_GenLegal(ByRef p As ChPos, ByRef ml As ChMoveList)
    Dim As ChMoveList pl
    Pos_GenPseudo(p, pl)
    ml.count = 0
    Dim As ChPos q
    For i As Long = 0 To pl.count - 1
        q = p
        Pos_MakeMove(q, pl.m(i))
        If Not Pos_Attacked(q, q.kingSq(p.side), q.side) Then
            ml.m(ml.count) = pl.m(i)
            ml.count += 1
        End If
    Next
End Sub

Function Pos_HasLegalMove(ByRef p As ChPos) As Boolean
    Dim As ChMoveList pl
    Pos_GenPseudo(p, pl)
    Dim As ChPos q
    For i As Long = 0 To pl.count - 1
        q = p
        Pos_MakeMove(q, pl.m(i))
        If Not Pos_Attacked(q, q.kingSq(p.side), q.side) Then Return True
    Next
    Return False
End Function

Function Mv_Same(ByRef a As ChMove, ByRef b As ChMove) As Boolean
    Return a.from = b.from AndAlso a.dest = b.dest AndAlso a.promo = b.promo
End Function

Function Pos_FindLegal(ByRef p As ChPos, ByVal from As Long, ByVal dest As Long, ByVal promo As Long, ByRef m As ChMove) As Boolean
    Dim As ChMoveList ml
    Pos_GenLegal(p, ml)
    For i As Long = 0 To ml.count - 1
        If ml.m(i).from = from AndAlso ml.m(i).dest = dest AndAlso ml.m(i).promo = promo Then
            m = ml.m(i)
            Return True
        End If
    Next
    Return False
End Function

Function Pos_IsLegal(ByRef p As ChPos, ByRef m As ChMove) As Boolean
    Dim As ChMove t
    Return Pos_FindLegal(p, m.from, m.dest, m.promo, t)
End Function

Function Pos_Perft(ByRef p As ChPos, ByVal depth As Long) As LongInt
    If depth <= 0 Then Return 1
    Dim As ChMoveList ml
    Pos_GenLegal(p, ml)
    If depth = 1 Then Return ml.count
    Dim As LongInt total = 0
    Dim As ChPos q
    For i As Long = 0 To ml.count - 1
        q = p
        Pos_MakeMove(q, ml.m(i))
        total += Pos_Perft(q, depth - 1)
    Next
    Return total
End Function

' Material counts used by the dead-position rules.
Private Sub CountMaterial(ByRef p As ChPos, cnt() As Long, bishSq() As Long)
    ' cnt(color, type); bishSq(color, 0/1) = bishops on light/dark squares
    For c As Long = 0 To 1
        For t As Long = 0 To 6: cnt(c, t) = 0: Next
        bishSq(c, 0) = 0: bishSq(c, 1) = 0
    Next
    For s As Long = 0 To 63
        Dim As Long pc = p.sq(s)
        If pc <> 0 Then
            cnt(PieceColor(pc), PieceType(pc)) += 1
            If PieceType(pc) = PC_BISHOP Then bishSq(PieceColor(pc), (SqFile(s) + SqRank(s)) And 1) += 1
        End If
    Next
End Sub

' Dead position: neither side can checkmate by any series of legal moves.
' Detected: K v K; K+minor v K; any number of bishops (both sides) all on one square colour.
' Not detected (documented limitation): blocked pawn fortresses and other rare constructions.
Function Pos_IsDeadPosition(ByRef p As ChPos) As Boolean
    Return Not Pos_CanEverMate(p, CLR_WHITE) AndAlso Not Pos_CanEverMate(p, CLR_BLACK)
End Function

' Can colour clr ever deliver checkmate (by any legal sequence, helpmate included)?
' Used for timeout adjudication (FIDE 6.9) and dead positions. Conservative: returns True when unsure.
Function Pos_CanEverMate(ByRef p As ChPos, ByVal clr As Long) As Boolean
    Dim As Long cnt(0 To 1, 0 To 6), bs(0 To 1, 0 To 1)
    CountMaterial(p, cnt(), bs())
    Dim As Long o = 1 - clr
    If cnt(clr, PC_PAWN) + cnt(clr, PC_ROOK) + cnt(clr, PC_QUEEN) > 0 Then Return True
    Dim As Long minors = cnt(clr, PC_KNIGHT) + cnt(clr, PC_BISHOP)
    If minors = 0 Then Return False
    Dim As Long oppOther = cnt(o, PC_PAWN) + cnt(o, PC_KNIGHT) + cnt(o, PC_BISHOP) + cnt(o, PC_ROOK) + cnt(o, PC_QUEEN)
    If cnt(clr, PC_KNIGHT) = 0 Then
        ' only bishops: mate needs bishops on both colours, or an opponent piece that can block
        ' on the other colour (anything except bishops of the same colour as ours)
        If bs(clr, 0) > 0 AndAlso bs(clr, 1) > 0 Then Return True
        Dim As Long ourColour = IIf(bs(clr, 0) > 0, 0, 1)
        If cnt(o, PC_PAWN) + cnt(o, PC_KNIGHT) + cnt(o, PC_ROOK) + cnt(o, PC_QUEEN) > 0 Then Return True
        If bs(o, 1 - ourColour) > 0 Then Return True
        Return False
    End If
    ' at least one knight
    If minors >= 2 Then Return True
    ' a single knight can only mate with help from an opponent piece
    Return oppOther > 0
End Function

Function Pos_Status(ByRef p As ChPos) As Long
    If Not Pos_HasLegalMove(p) Then
        If Pos_InCheck(p) Then Return ST_CHECKMATE
        Return ST_STALEMATE
    End If
    If Pos_IsDeadPosition(p) Then Return ST_DEAD
    Return ST_NORMAL
End Function

' Repetition key (FIDE 9.2.3): same pieces, side to move, castling rights and
' en passant possibilities. The en passant file only counts if a legal capture exists.
Function Pos_RepKey(ByRef p As ChPos) As ULongInt
    Ch_Init()
    Dim As ULongInt h = 0
    For s As Long = 0 To 63
        If p.sq(s) Then h Xor= zPiece(p.sq(s), s)
    Next
    If p.side = CLR_BLACK Then h Xor= zSide
    h Xor= zCastle(p.castle And 15)
    If p.ep >= 0 Then
        Dim As ChMoveList ml
        Pos_GenLegal(p, ml)
        For i As Long = 0 To ml.count - 1
            If ml.m(i).flags And MF_EP Then h Xor= zEp(SqFile(p.ep)): Exit For
        Next
    End If
    Return h
End Function

Function Pos_Material(ByRef p As ChPos, ByVal clr As Long) As Long
    Dim As Long total = 0
    For s As Long = 0 To 63
        If p.sq(s) <> 0 AndAlso PieceColor(p.sq(s)) = clr Then total += Piece_Value(PieceType(p.sq(s)))
    Next
    Return total
End Function

Function Mv_ToUCI(ByRef m As ChMove) As String
    Dim As String s = Sq_Name(m.from) & Sq_Name(m.dest)
    If m.promo Then s &= LCase(Piece_Letter(m.promo))
    Return s
End Function

Function Mv_FromUCI(ByRef p As ChPos, ByRef s As String, ByRef m As ChMove) As Boolean
    Dim As String t = LCase(Trim(s))
    If Len(t) < 4 OrElse Len(t) > 5 Then Return False
    Dim As Long f = Sq_Parse(Left(t, 2)), d = Sq_Parse(Mid(t, 3, 2))
    If f < 0 OrElse d < 0 Then Return False
    Dim As Long pr = 0
    If Len(t) = 5 Then
        pr = LetterToType(t[4])
        If pr < PC_KNIGHT OrElse pr > PC_QUEEN Then Return False
    End If
    Return Pos_FindLegal(p, f, d, pr, m)
End Function

Function Mv_ToSAN(ByRef p As ChPos, ByRef m As ChMove) As String
    Dim As String s
    Dim As Long t = PieceType(m.pc)
    If m.flags And MF_CASTLE Then
        s = IIf(SqFile(m.dest) = 6, "O-O", "O-O-O")
    ElseIf t = PC_PAWN Then
        If m.flags And MF_CAPTURE Then s = Chr(97 + SqFile(m.from)) & "x"
        s &= Sq_Name(m.dest)
        If m.promo Then s &= "=" & Piece_Letter(m.promo)
    Else
        s = Piece_Letter(t)
        Dim As ChMoveList ml
        Pos_GenLegal(p, ml)
        Dim As Long amb = 0, sameFile = 0, sameRank = 0
        For i As Long = 0 To ml.count - 1
            With ml.m(i)
                If .dest = m.dest AndAlso .from <> m.from AndAlso PieceType(.pc) = t Then
                    amb += 1
                    If SqFile(.from) = SqFile(m.from) Then sameFile += 1
                    If SqRank(.from) = SqRank(m.from) Then sameRank += 1
                End If
            End With
        Next
        If amb > 0 Then
            If sameFile = 0 Then
                s &= Chr(97 + SqFile(m.from))
            ElseIf sameRank = 0 Then
                s &= Chr(49 + SqRank(m.from))
            Else
                s &= Sq_Name(m.from)
            End If
        End If
        If m.flags And MF_CAPTURE Then s &= "x"
        s &= Sq_Name(m.dest)
    End If
    Dim As ChPos q = p
    Pos_MakeMove(q, m)
    If Pos_InCheck(q) Then
        s &= IIf(Pos_HasLegalMove(q), "+", "#")
    End If
    Return s
End Function

' Accepts standard SAN plus common variants: missing/extra disambiguation,
' missing "x" or "=", 0-0 castling, "e.p.", check/annotation suffixes, and UCI.
Function Mv_FromSAN(ByRef p As ChPos, ByRef s As String, ByRef m As ChMove) As Boolean
    Dim As String t
    For i As Long = 0 To Len(s) - 1
        Select Case s[i]
        Case Asc("+"), Asc("#"), Asc("!"), Asc("?"), Asc("="), 32, 9
        Case Else
            t &= Chr(s[i])
        End Select
    Next
    Dim As Long epPos = InStr(t, "e.p.")
    If epPos > 1 Then t = Left(t, epPos - 1)
    If t = "" Then Return False
    Dim As ChMoveList ml
    Pos_GenLegal(p, ml)
    ' castling
    Dim As String u = UCase(t)
    If u = "O-O" OrElse u = "0-0" OrElse u = "O-O-O" OrElse u = "0-0-0" Then
        Dim As Long longC = (Len(u) = 5)
        For i As Long = 0 To ml.count - 1
            If (ml.m(i).flags And MF_CASTLE) AndAlso ((SqFile(ml.m(i).dest) = 2) = CBool(longC)) Then m = ml.m(i): Return True
        Next
        Return False
    End If
    ' piece letter
    Dim As Long pt = PC_PAWN, i0 = 0
    Select Case t[0]
    Case Asc("K"), Asc("Q"), Asc("R"), Asc("B"), Asc("N")
        pt = LetterToType(t[0]): i0 = 1
    End Select
    ' promotion suffix
    Dim As Long promo = 0, L = Len(t)
    If L >= 3 Then
        Select Case t[L - 1]
        Case Asc("Q"), Asc("R"), Asc("B"), Asc("N"), Asc("q"), Asc("r"), Asc("n")
            promo = LetterToType(t[L - 1]): L -= 1
        Case Asc("b")
            ' lowercase b at the end is a promotion only after a rank 1/8 square
            If t[L - 2] = Asc("1") OrElse t[L - 2] = Asc("8") Then promo = PC_BISHOP: L -= 1
        End Select
    End If
    If L - i0 < 2 Then Return False
    Dim As Long dest = Sq_Parse(Mid(t, L - 1, 2))
    If dest < 0 Then Return False
    Dim As Long ff = -1, fr = -1
    For i As Long = i0 To L - 3
        Dim As Long c = t[i]
        If c >= Asc("a") AndAlso c <= Asc("h") Then
            ff = c - Asc("a")
        ElseIf c >= Asc("1") AndAlso c <= Asc("8") Then
            fr = c - Asc("1")
        ElseIf c = Asc("x") OrElse c = Asc("-") OrElse c = Asc(":") Then
        Else
            Return False
        End If
    Next
    Dim As Long found = 0
    For i As Long = 0 To ml.count - 1
        With ml.m(i)
            If .dest <> dest OrElse PieceType(.pc) <> pt OrElse .promo <> promo Then Continue For
            If .flags And MF_CASTLE Then Continue For
            If ff >= 0 AndAlso SqFile(.from) <> ff Then Continue For
            If fr >= 0 AndAlso SqRank(.from) <> fr Then Continue For
            ' a pawn capture needs its file given ("exd5"); "d5" means the push
            If pt = PC_PAWN AndAlso ff < 0 AndAlso SqFile(.from) <> SqFile(.dest) Then Continue For
            found += 1
            m = ml.m(i)
        End With
    Next
    If found = 1 Then Return True
    If found = 0 AndAlso pt = PC_PAWN Then Return Mv_FromUCI(p, s, m)
    Return False
End Function
