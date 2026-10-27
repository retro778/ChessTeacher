' tutor.bas - offline tutor logic
#include once "tutor.bi"
#include once "i18n.bi"

' Does the piece on 'from' attack 'target' (pseudo-legal, ignoring pins)?
Function Tut_PieceAttacks(ByRef p As ChPos, ByVal from As Long, ByVal target As Long) As Boolean
    Dim As Long pc = p.sq(from)
    If pc = 0 OrElse from = target Then Return False
    Dim As Long t = PieceType(pc), c = PieceColor(pc)
    Dim As Long df = SqFile(target) - SqFile(from), dr = SqRank(target) - SqRank(from)
    Select Case t
    Case PC_PAWN
        Return Abs(df) = 1 AndAlso dr = IIf(c = CLR_WHITE, 1, -1)
    Case PC_KNIGHT
        Return (Abs(df) = 1 AndAlso Abs(dr) = 2) OrElse (Abs(df) = 2 AndAlso Abs(dr) = 1)
    Case PC_KING
        Return Abs(df) <= 1 AndAlso Abs(dr) <= 1
    Case Else
        Dim As Long diag = IIf(Abs(df) = Abs(dr) AndAlso df <> 0, 1, 0)
        Dim As Long orth = IIf((df = 0) Xor (dr = 0), 1, 0)
        If t = PC_BISHOP AndAlso diag = 0 Then Return False
        If t = PC_ROOK AndAlso orth = 0 Then Return False
        If t = PC_QUEEN AndAlso diag = 0 AndAlso orth = 0 Then Return False
        Dim As Long sf = Sgn(df), sr = Sgn(dr)
        Dim As Long f = SqFile(from) + sf, r = SqRank(from) + sr
        While MakeSq(f, r) <> target
            If p.sq(MakeSq(f, r)) <> 0 Then Return False
            f += sf: r += sr
        Wend
        Return True
    End Select
End Function

' Values (1,3,3,5,9,100) of the pieces of byColor attacking target; returns their number.
Function Tut_Attackers(ByRef p As ChPos, ByVal target As Long, ByVal byColor As Long, vals() As Long) As Long
    Dim As Long n = 0
    ReDim vals(0 To 15)
    For s As Long = 0 To 63
        Dim As Long pc = p.sq(s)
        If CBool(pc <> 0 AndAlso PieceColor(pc) = byColor) AndAlso Tut_PieceAttacks(p, s, target) Then
            If n <= 15 Then vals(n) = IIf(PieceType(pc) = PC_KING, 100, Piece_Value(PieceType(pc)))
            n += 1
        End If
    Next
    Return n
End Function

' Pieces of 'side' (not the king) that are attacked and not defended enough:
' undefended, or attacked by a cheaper piece. A heuristic (pins and x-rays are ignored).
Function Tut_HangingPieces(ByRef p As ChPos, ByVal side As Long, sqs() As Long) As Long
    Dim As Long n = 0
    ReDim sqs(0 To 15)
    For s As Long = 0 To 63
        Dim As Long pc = p.sq(s)
        If pc = 0 OrElse PieceColor(pc) <> side OrElse PieceType(pc) = PC_KING Then Continue For
        Dim As Long av(Any), dv(Any)
        Dim As Long na = Tut_Attackers(p, s, 1 - side, av())
        If na = 0 Then Continue For
        Dim As Long nd = Tut_Attackers(p, s, side, dv())
        Dim As Long minA = 1000
        For k As Long = 0 To IIf(na > 16, 16, na) - 1
            If av(k) < minA Then minA = av(k)
        Next
        Dim As Long v = Piece_Value(PieceType(pc))
        ' a defended piece attacked only by the king is safe
        If nd = 0 OrElse (minA < v AndAlso minA < 100) Then
            If n <= 15 Then sqs(n) = s
            n += 1
        End If
    Next
    Return n
End Function

' Could 'side' mate in one move (as if it were its turn)?
Function Tut_MateInOne(ByRef p As ChPos, ByVal side As Long, ByRef m As ChMove) As Boolean
    Dim As ChPos q = p
    If q.side <> side Then
        ' "null move": only meaningful when the side to move is not in check
        If Pos_InCheck(q) Then Return False
        q.side = side
        q.ep = -1
    End If
    Dim As ChMoveList ml
    Pos_GenLegal(q, ml)
    Dim As ChPos r
    For i As Long = 0 To ml.count - 1
        r = q
        Pos_MakeMove(r, ml.m(i))
        If Pos_InCheck(r) AndAlso Not Pos_HasLegalMove(r) Then m = ml.m(i): Return True
    Next
    Return False
End Function

' Number of valuable enemy targets (king, or pieces worth at least 3, or undefended)
' attacked by the piece on sq after a move.
Function Tut_ForkTargets(ByRef after As ChPos, ByVal sq As Long) As Long
    Dim As Long pc = after.sq(sq)
    If pc = 0 Then Return 0
    Dim As Long c = PieceColor(pc), n = 0
    Dim As Long myV = Piece_Value(PieceType(pc))
    For s As Long = 0 To 63
        Dim As Long tp = after.sq(s)
        If tp = 0 OrElse PieceColor(tp) = c Then Continue For
        If Not Tut_PieceAttacks(after, sq, s) Then Continue For
        Dim As Long tv = IIf(PieceType(tp) = PC_KING, 100, Piece_Value(PieceType(tp)))
        Dim As Long dv(Any)
        Dim As Long defended = Tut_Attackers(after, s, 1 - c, dv())
        If tv = 100 OrElse tv > myV OrElse (defended = 0 AndAlso tv >= 3) Then n += 1
    Next
    Return n
End Function

' What does a move do? (used for hints and explanations)
Function Tut_Motif(ByRef p As ChPos, ByRef m As ChMove) As String
    Dim As ChPos q = p
    Pos_MakeMove(q, m)
    If Pos_Status(q) = ST_CHECKMATE Then Return "mate"
    If m.promo <> 0 Then Return "promote"
    If m.flags And MF_CAPTURE Then
        Dim As Long cv = Piece_Value(PieceType(m.cap)), mv = Piece_Value(PieceType(m.pc))
        Dim As Long dv(Any)
        Dim As Long recapture = Tut_Attackers(q, m.dest, q.side, dv())
        If recapture = 0 OrElse cv > mv OrElse PieceType(m.pc) = PC_KING Then Return "winmaterial"
        Return "capture"
    End If
    If Tut_ForkTargets(q, m.dest) >= 2 Then Return "fork"
    If Pos_InCheck(q) Then Return "check"
    If m.flags And MF_CASTLE Then Return "castle"
    ' a new threat: the moved piece attacks an enemy piece that is not defended enough
    Dim As Long hs(Any)
    Dim As Long nh = Tut_HangingPieces(q, q.side, hs())
    For i As Long = 0 To nh - 1
        If i <= 15 AndAlso Tut_PieceAttacks(q, m.dest, hs(i)) Then Return "threat"
    Next
    Dim As Long t = PieceType(m.pc), back = IIf(p.side = CLR_WHITE, 0, 7)
    If p.fullmove <= 12 AndAlso (t = PC_KNIGHT OrElse t = PC_BISHOP) AndAlso SqRank(m.from) = back Then Return "develop"
    Select Case Sq_Name(m.dest)
    Case "d4", "e4", "d5", "e5"
        If t = PC_PAWN OrElse t = PC_KNIGHT Then Return "center"
    End Select
    ' moving a piece that was in danger
    Dim As Long hb(Any)
    Dim As Long nb = Tut_HangingPieces(p, p.side, hb())
    For i As Long = 0 To nb - 1
        If i <= 15 AndAlso hb(i) = m.from Then Return "rescue"
    Next
    Return "improve"
End Function

Function Tut_PieceName(ByVal pc As Long) As String
    Return Tr("piece." & PieceType(pc))
End Function

Function Tut_SanLine(ByRef p As ChPos, ByRef pvUci As String, ByVal maxPlies As Long) As String
    Dim As ChPos q = p
    Dim As String s, pv = Trim(pvUci) & " "
    Dim As Long a = 1, k = 0
    While a <= Len(pv) AndAlso k < maxPlies
        Dim As Long b = InStr(a, pv, " ")
        Dim As String w = Mid(pv, a, b - a)
        a = b + 1
        If w = "" Then Continue While
        Dim As ChMove m
        If Not Mv_FromUCI(q, w, m) Then Exit While
        If q.side = CLR_WHITE Then
            s &= IIf(s = "", "", " ") & q.fullmove & "." & Mv_ToSAN(q, m)
        ElseIf k = 0 Then
            s &= q.fullmove & "..." & Mv_ToSAN(q, m)
        Else
            s &= " " & Mv_ToSAN(q, m)
        End If
        Pos_MakeMove(q, m)
        k += 1
    Wend
    Return s
End Function

Private Function NotaT(ByRef s As String) As String
    Return "`" & s & "`"
End Function

' Hint levels: 1 idea, 2 the piece or area, 3 candidate moves (shown by the caller as arrows),
' 4 the move with its continuation. bestUci is the engine's (verified) best move.
Function Tut_Hint(ByVal level As Long, ByRef p As ChPos, ByRef bestUci As String, ByRef pvUci As String) As String
    Dim As ChMove m
    If Not Mv_FromUCI(p, bestUci, m) Then Return Tr("tut.hint.none")
    Dim As String motif = Tut_Motif(p, m)
    Select Case level
    Case 1
        ' if one of our pieces is in danger and the best move saves it, say so first
        If motif = "rescue" Then Return Tr("tut.hint1.rescue")
        Return Tr("tut.hint1." & motif)
    Case 2
        Return TrF("tut.hint2", Tut_PieceName(m.pc), NotaT(Sq_Name(m.from)))
    Case 3
        Return Tr("tut.hint3")
    Case Else
        Dim As String san = Mv_ToSAN(p, m)
        Dim As String line1 = Tut_SanLine(p, pvUci, 6)
        Dim As String why = Tr("tut.why4." & motif)
        Return TrF("tut.hint4", NotaT(san), why, NotaT(line1))
    End Select
End Function

' Threat report for the side to move (guided mode). markSq receives a square to highlight.
Function Tut_ThreatText(ByRef p As ChPos, ByRef markSq As Long) As String
    markSq = -1
    Dim As ChMove mm
    If Not Pos_InCheck(p) AndAlso Tut_MateInOne(p, 1 - p.side, mm) Then
        markSq = mm.dest
        Return TrF("tut.threat.mate", NotaT(Sq_Name(mm.dest)))
    End If
    Dim As Long hs(Any)
    Dim As Long n = Tut_HangingPieces(p, p.side, hs())
    If n > 0 Then
        ' the most valuable piece in danger
        Dim As Long bestI = 0
        For i As Long = 1 To IIf(n > 16, 16, n) - 1
            If Piece_Value(PieceType(p.sq(hs(i)))) > Piece_Value(PieceType(p.sq(hs(bestI)))) Then bestI = i
        Next
        markSq = hs(bestI)
        Return TrF("tut.threat.hanging", Tut_PieceName(p.sq(markSq)), NotaT(Sq_Name(markSq)))
    End If
    Return ""
End Function

' Why was a move a mistake? replyPv = the opponent's best line after the move (UCI),
' replyIsMate = the opponent mates. Fills category (links to lessons).
Function Tut_Explain(ByRef before As ChPos, ByRef userMove As ChMove, ByRef bestUci As String, ByRef replyPv As String, ByVal replyIsMate As Long, ByVal lossCp As Long, ByRef category As String) As String
    Dim As ChPos after = before
    Pos_MakeMove(after, userMove)
    Dim As String bestSan
    Dim As ChMove bm
    Dim As Long haveBest = IIf(Mv_FromUCI(before, bestUci, bm), 1, 0)
    If haveBest Then bestSan = Mv_ToSAN(before, bm)
    Dim As String reply = Trim(replyPv)
    Dim As Long sp = InStr(reply, " ")
    If sp > 0 Then reply = Left(reply, sp - 1)
    Dim As ChMove rm
    Dim As Long haveReply = IIf(Mv_FromUCI(after, reply, rm), 1, 0)
    Dim As String replyLine = Tut_SanLine(after, replyPv, 5)
    Dim As String tail = IIf(haveBest, " " & TrF("tut.why.better", NotaT(bestSan)), "")
    If replyIsMate Then
        category = "allowsmate"
        Return TrF("tut.why.allowsmate", NotaT(replyLine)) & tail
    End If
    If haveBest Then
        Dim As String bmotif = Tut_Motif(before, bm)
        If bmotif = "mate" Then category = "missedmate": Return TrF("tut.why.missedmate", NotaT(bestSan))
    End If
    If haveReply AndAlso (rm.flags And MF_CAPTURE) Then
        Dim As Long v = Piece_Value(PieceType(rm.cap))
        If v >= 3 Then
            category = "hanging"
            Return TrF("tut.why.hanging", Tut_PieceName(rm.cap), NotaT(Sq_Name(rm.dest)), NotaT(replyLine)) & tail
        ElseIf v = 1 AndAlso lossCp < 250 Then
            category = "pawn"
            Return TrF("tut.why.pawn", NotaT(replyLine)) & tail
        End If
    End If
    If haveReply Then
        Dim As ChPos r = after
        Pos_MakeMove(r, rm)
        If Tut_ForkTargets(r, rm.dest) >= 2 Then
            category = "fork"
            Return TrF("tut.why.fork", NotaT(replyLine)) & tail
        End If
    End If
    If haveBest Then
        Dim As String bmotif = Tut_Motif(before, bm)
        If bmotif = "winmaterial" Then category = "missedwin": Return TrF("tut.why.missedwin", NotaT(bestSan))
    End If
    ' the king lost its shelter or castling rights early
    If PieceType(userMove.pc) = PC_KING AndAlso (userMove.flags And MF_CASTLE) = 0 AndAlso before.fullmove <= 15 Then
        category = "kingsafety"
        Return Tr("tut.why.kingsafety") & tail
    End If
    category = "generic"
    Dim As Long pawns10 = (lossCp + 5) \ 10
    Return TrF("tut.why.generic", NotaT((pawns10 \ 10) & "." & (pawns10 Mod 10)), IIf(replyLine <> "", NotaT(replyLine), "-")) & tail
End Function

' ---------------- opening plans ----------------
Type OpeningPlan
    moves As String
    nm(0 To 1) As String
    plan(0 To 1) As String
End Type
Dim Shared As OpeningPlan opPlans(0 To 199)
Dim Shared As Long opN

Function Tut_LoadOpenings(ByRef path As String) As Long
    opN = 0
    Dim As Long fh = FreeFile
    If Open(path For Input As #fh) <> 0 Then Return 0
    Dim As String ln
    Dim As Long cur = -1
    While Not EOF(fh)
        Line Input #fh, ln
        ln = Trim(ln, Any !" \t\r")
        If ln = "" OrElse Left(ln, 1) = "#" Then Continue While
        If ln = "opening" Then
            If opN < 200 Then cur = opN: opN += 1: opPlans(cur).moves = ""
            Continue While
        End If
        Dim As Long eq = InStr(ln, "=")
        If eq = 0 OrElse cur < 0 Then Continue While
        Dim As String k = Trim(Left(ln, eq - 1)), v = Trim(Mid(ln, eq + 1))
        Select Case k
        Case "moves": opPlans(cur).moves = v
        Case "name.en": opPlans(cur).nm(0) = v
        Case "name.he": opPlans(cur).nm(1) = v
        Case "plan.en": opPlans(cur).plan(0) = v
        Case "plan.he": opPlans(cur).plan(1) = v
        End Select
    Wend
    Close #fh
    Return opN
End Function

Function Tut_OpeningCount() As Long
    Return opN
End Function

' longest opening whose moves start the game
Function Tut_OpeningFor(ByRef uciMoves As String, ByVal lang As Long, ByRef nm As String, ByRef plan As String) As Boolean
    Dim As Long best = -1, bestLen = 0
    Dim As String g = Trim(uciMoves) & " "
    For i As Long = 0 To opN - 1
        Dim As String m = opPlans(i).moves & " "
        If Len(m) > bestLen AndAlso Left(g, Len(m)) = m Then best = i: bestLen = Len(m)
    Next
    If best < 0 Then Return False
    nm = IIf(opPlans(best).nm(lang) <> "", opPlans(best).nm(lang), opPlans(best).nm(0))
    plan = IIf(opPlans(best).plan(lang) <> "", opPlans(best).plan(lang), opPlans(best).plan(0))
    Return True
End Function

Function Tut_OpeningCheck(ByVal i As Long, ByRef problem As String) As Boolean
    problem = ""
    With opPlans(i)
        If .nm(0) = "" OrElse .nm(1) = "" OrElse .plan(0) = "" OrElse .plan(1) = "" Then problem = "text missing in a language": Return False
        Dim As ChPos p
        Pos_SetStart(p)
        Dim As String s = .moves & " "
        Dim As Long a = 1
        While a <= Len(s)
            Dim As Long b = InStr(a, s, " ")
            If b > a Then
                Dim As ChMove m
                If Not Mv_FromUCI(p, Mid(s, a, b - a), m) Then problem = "illegal move " & Mid(s, a, b - a): Return False
                Pos_MakeMove(p, m)
            End If
            a = b + 1
        Wend
    End With
    Return True
End Function

Function Tut_OpeningMoves(ByVal i As Long) As String
    If i < 0 OrElse i >= opN Then Return ""
    Return opPlans(i).moves
End Function

Function Tut_OpeningName(ByVal i As Long, ByVal lang As Long) As String
    If i < 0 OrElse i >= opN Then Return ""
    Return IIf(opPlans(i).nm(lang) <> "", opPlans(i).nm(lang), opPlans(i).nm(0))
End Function

Function Tut_OpeningPlan(ByVal i As Long, ByVal lang As Long) As String
    If i < 0 OrElse i >= opN Then Return ""
    Return IIf(opPlans(i).plan(lang) <> "", opPlans(i).plan(lang), opPlans(i).plan(0))
End Function
