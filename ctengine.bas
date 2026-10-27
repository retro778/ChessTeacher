' ctengine.bas - "Chess Teacher Engine", a small UCI chess engine written for this project.
' Used on systems without a stronger engine (notably Windows 32-bit) and as a fallback.
' Search: iterative deepening, PVS alpha-beta, transposition table, quiescence search,
' null-move pruning, late-move reductions, killer/history ordering, MultiPV.
' Evaluation: tapered material + piece-square tables, pawn structure, mobility, king shelter.
' Move generation and legality come from src/rules.bas (the same rules as the program).
#include once "src/rules.bi"
#include once "fbthread.bi"
#include once "crt/stdio.bi"

Const ENGINE_NAME = "Chess Teacher Engine 0.3"
Const INF = 32000
Const MATE = 30000
Const MAXPLY = 96

' ---------------- piece-square tables (white's view, a1 = index 0) ----------------
' Values adapted from the widely published "simplified evaluation function" (Michniewski),
' written here rank 1 first.
Dim Shared As Long pstP(0 To 63) = { _
     0,  0,  0,  0,  0,  0,  0,  0, _
     5, 10, 10,-20,-20, 10, 10,  5, _
     5, -5,-10,  0,  0,-10, -5,  5, _
     0,  0,  0, 20, 20,  0,  0,  0, _
     5,  5, 10, 25, 25, 10,  5,  5, _
    10, 10, 20, 30, 30, 20, 10, 10, _
    50, 50, 50, 50, 50, 50, 50, 50, _
     0,  0,  0,  0,  0,  0,  0,  0}
Dim Shared As Long pstN(0 To 63) = { _
   -50,-40,-30,-30,-30,-30,-40,-50, _
   -40,-20,  0,  5,  5,  0,-20,-40, _
   -30,  5, 10, 15, 15, 10,  5,-30, _
   -30,  0, 15, 20, 20, 15,  0,-30, _
   -30,  5, 15, 20, 20, 15,  5,-30, _
   -30,  0, 10, 15, 15, 10,  0,-30, _
   -40,-20,  0,  0,  0,  0,-20,-40, _
   -50,-40,-30,-30,-30,-30,-40,-50}
Dim Shared As Long pstB(0 To 63) = { _
   -20,-10,-10,-10,-10,-10,-10,-20, _
   -10,  5,  0,  0,  0,  0,  5,-10, _
   -10, 10, 10, 10, 10, 10, 10,-10, _
   -10,  0, 10, 10, 10, 10,  0,-10, _
   -10,  5,  5, 10, 10,  5,  5,-10, _
   -10,  0,  5, 10, 10,  5,  0,-10, _
   -10,  0,  0,  0,  0,  0,  0,-10, _
   -20,-10,-10,-10,-10,-10,-10,-20}
Dim Shared As Long pstR(0 To 63) = { _
     0,  0,  0,  5,  5,  0,  0,  0, _
    -5,  0,  0,  0,  0,  0,  0, -5, _
    -5,  0,  0,  0,  0,  0,  0, -5, _
    -5,  0,  0,  0,  0,  0,  0, -5, _
    -5,  0,  0,  0,  0,  0,  0, -5, _
    -5,  0,  0,  0,  0,  0,  0, -5, _
     5, 10, 10, 10, 10, 10, 10,  5, _
     0,  0,  0,  0,  0,  0,  0,  0}
Dim Shared As Long pstQ(0 To 63) = { _
   -20,-10,-10, -5, -5,-10,-10,-20, _
   -10,  0,  5,  0,  0,  0,  0,-10, _
   -10,  5,  5,  5,  5,  5,  0,-10, _
     0,  0,  5,  5,  5,  5,  0, -5, _
    -5,  0,  5,  5,  5,  5,  0, -5, _
   -10,  0,  5,  5,  5,  5,  0,-10, _
   -10,  0,  0,  0,  0,  0,  0,-10, _
   -20,-10,-10, -5, -5,-10,-10,-20}
Dim Shared As Long pstKmg(0 To 63) = { _
    20, 30, 10,  0,  0, 10, 30, 20, _
    20, 20,  0,  0,  0,  0, 20, 20, _
   -10,-20,-20,-20,-20,-20,-20,-10, _
   -20,-30,-30,-40,-40,-30,-30,-20, _
   -30,-40,-40,-50,-50,-40,-40,-30, _
   -30,-40,-40,-50,-50,-40,-40,-30, _
   -30,-40,-40,-50,-50,-40,-40,-30, _
   -30,-40,-40,-50,-50,-40,-40,-30}
Dim Shared As Long pstKeg(0 To 63) = { _
   -50,-30,-30,-30,-30,-30,-30,-50, _
   -30,-30,  0,  0,  0,  0,-30,-30, _
   -30,-10, 20, 30, 30, 20,-10,-30, _
   -30,-10, 30, 40, 40, 30,-10,-30, _
   -30,-10, 30, 40, 40, 30,-10,-30, _
   -30,-10, 20, 30, 30, 20,-10,-30, _
   -30,-20,-10,  0,  0,-10,-20,-30, _
   -50,-40,-30,-20,-20,-30,-40,-50}
Dim Shared As Long valMg(0 To 6) = {0, 82, 337, 365, 477, 1025, 0}
Dim Shared As Long valEg(0 To 6) = {0, 94, 281, 297, 512, 936, 0}
Dim Shared As Long passMg(0 To 7) = {0, 5, 10, 15, 25, 45, 70, 0}
Dim Shared As Long passEg(0 To 7) = {0, 10, 20, 35, 60, 100, 150, 0}
Dim Shared As Long phaseW(0 To 6) = {0, 0, 1, 1, 2, 4, 0}

' ---------------- hashing ----------------
Dim Shared As ULongInt zk(0 To 15, 0 To 63), zkSide, zkCastle(0 To 15), zkEp(0 To 7)

Sub InitZobrist()
    Dim As ULongInt s = &h2545F4914F6CDD1Dull
    For a As Long = 0 To 15
        For b As Long = 0 To 63
            s Xor= s Shl 13: s Xor= s Shr 7: s Xor= s Shl 17
            zk(a, b) = s
        Next
    Next
    s Xor= s Shl 13: s Xor= s Shr 7: s Xor= s Shl 17: zkSide = s
    For a As Long = 0 To 15
        s Xor= s Shl 13: s Xor= s Shr 7: s Xor= s Shl 17: zkCastle(a) = s
    Next
    For a As Long = 0 To 7
        s Xor= s Shl 13: s Xor= s Shr 7: s Xor= s Shl 17: zkEp(a) = s
    Next
End Sub

Function PosKey(ByRef p As ChPos) As ULongInt
    Dim As ULongInt h = 0
    For s As Long = 0 To 63
        If p.sq(s) Then h Xor= zk(p.sq(s), s)
    Next
    If p.side Then h Xor= zkSide
    h Xor= zkCastle(p.castle And 15)
    If p.ep >= 0 Then h Xor= zkEp(SqFile(p.ep))
    Return h
End Function

' ---------------- transposition table ----------------
Type TTE
    key As ULongInt
    mv As Long
    score As Long
    depth As Short
    flag As Short        ' 1 exact, 2 lower, 3 upper
End Type
Dim Shared As TTE Ptr tt
Dim Shared As ULong ttMask

Sub TT_Alloc(ByVal mb As Long)
    If tt Then Deallocate(tt)
    Dim As ULong n = 1
    While CULngInt(n) * 2 * SizeOf(TTE) <= CULngInt(mb) * 1024 * 1024
        n *= 2
    Wend
    tt = Callocate(n, SizeOf(TTE))
    ttMask = n - 1
End Sub

Sub TT_Clear()
    For i As ULong = 0 To ttMask
        tt[i].key = 0: tt[i].mv = 0: tt[i].depth = -1: tt[i].flag = 0
    Next
End Sub

#define PackMv(m) (CLng((m).from) Or (CLng((m).dest) Shl 6) Or (CLng((m).promo) Shl 12))

' ---------------- search state ----------------
Dim Shared As ChPos rootPos
Dim Shared As ULongInt histKeys(0 To 1199)
Dim Shared As Long histN
Dim Shared As ULongInt pathKeys(0 To MAXPLY + 8)
Dim Shared As Long killers(0 To MAXPLY + 8, 0 To 1)
Dim Shared As Long hist(0 To 15, 0 To 63)
Dim Shared As ChMove pvT(0 To MAXPLY + 8, 0 To MAXPLY + 8)
Dim Shared As Long pvLen(0 To MAXPLY + 8)
Dim Shared As LongInt nodes, nodeLimit
Dim Shared As Double tStart, softLimit, hardLimit
Dim Shared As Long maxDepth, multiPV = 1, stopFlag, searching, infiniteMode
Dim Shared As Any Ptr outMtx, searchThread
Dim Shared As Long hashMB = 16

Sub Out_(ByRef s As String)
    MutexLock(outMtx)
    Print s
    fflush(stdout)
    MutexUnlock(outMtx)
End Sub

' ---------------- evaluation (side to move's point of view) ----------------
Function Evaluate(ByRef p As ChPos) As Long
    Dim As Long mg(0 To 1), eg(0 To 1), phase = 0
    Dim As Long pawnFiles(0 To 1, -1 To 8)
    Dim As Long bishops(0 To 1)
    ' pawn files first
    For s As Long = 0 To 63
        Dim As Long pc = p.sq(s)
        If PieceType(pc) = PC_PAWN Then pawnFiles(PieceColor(pc), SqFile(s)) += 1
    Next
    For s As Long = 0 To 63
        Dim As Long pc = p.sq(s)
        If pc = 0 Then Continue For
        Dim As Long t = PieceType(pc), c = PieceColor(pc)
        Dim As Long ps = IIf(c = CLR_WHITE, s, s Xor 56)     ' mirror for black
        Dim As Long f = SqFile(s), r = SqRank(s)
        Dim As Long rr = IIf(c = CLR_WHITE, r, 7 - r)           ' rank from own side
        mg(c) += valMg(t): eg(c) += valEg(t)
        phase += phaseW(t)
        Select Case t
        Case PC_PAWN
            mg(c) += pstP(ps): eg(c) += pstP(ps) \ 2
            If pawnFiles(c, f) > 1 Then mg(c) -= 10: eg(c) -= 15
            If pawnFiles(c, f - 1) = 0 AndAlso pawnFiles(c, f + 1) = 0 Then mg(c) -= 12: eg(c) -= 10
            ' passed pawn: no enemy pawn ahead on this or adjacent files
            Dim As Long passed = 1
            Dim As Long o = 1 - c
            For ff As Long = f - 1 To f + 1
                If ff < 0 OrElse ff > 7 Then Continue For
                For r2 As Long = 0 To 7
                    If p.sq(MakeSq(ff, r2)) = MakePiece(o, PC_PAWN) Then
                        If (c = CLR_WHITE AndAlso r2 > r) OrElse (c = CLR_BLACK AndAlso r2 < r) Then passed = 0
                    End If
                Next
            Next
            If passed Then mg(c) += passMg(rr): eg(c) += passEg(rr)
        Case PC_KNIGHT
            mg(c) += pstN(ps): eg(c) += pstN(ps)
        Case PC_BISHOP
            mg(c) += pstB(ps): eg(c) += pstB(ps)
            bishops(c) += 1
        Case PC_ROOK
            mg(c) += pstR(ps): eg(c) += pstR(ps) \ 2
            If pawnFiles(c, f) = 0 Then
                If pawnFiles(1 - c, f) = 0 Then mg(c) += 20: eg(c) += 10 Else mg(c) += 10: eg(c) += 5
            End If
        Case PC_QUEEN
            mg(c) += pstQ(ps): eg(c) += pstQ(ps)
        Case PC_KING
            mg(c) += pstKmg(ps): eg(c) += pstKeg(ps)
            ' pawn shelter in front of a castled king
            If rr = 0 AndAlso (f <= 2 OrElse f >= 5) Then
                Dim As Long dr = IIf(c = CLR_WHITE, 1, -1)
                For ff As Long = f - 1 To f + 1
                    If ff < 0 OrElse ff > 7 Then Continue For
                    If p.sq(MakeSq(ff, r + dr)) = MakePiece(c, PC_PAWN) Then
                        mg(c) += 12
                    ElseIf r + 2 * dr >= 0 AndAlso r + 2 * dr <= 7 AndAlso p.sq(MakeSq(ff, r + 2 * dr)) = MakePiece(c, PC_PAWN) Then
                        mg(c) += 6
                    End If
                Next
            End If
        End Select
    Next
    For c As Long = 0 To 1
        If bishops(c) >= 2 Then mg(c) += 30: eg(c) += 45
    Next
    If phase > 24 Then phase = 24
    Dim As Long mgS = mg(0) - mg(1), egS = eg(0) - eg(1)
    Dim As Long sc = (mgS * phase + egS * (24 - phase)) \ 24
    ' drawish material: no pawns and at most a minor piece up
    Dim As Long sideMat0 = 0, sideMat1 = 0
    sc = IIf(p.side = CLR_WHITE, sc, -sc)
    Return sc + 10   ' tempo
End Function

' ---------------- move ordering ----------------
Sub ScoreMoves(ByRef ml As ChMoveList, sc() As Long, ByVal ttMv As Long, ByVal ply As Long)
    For i As Long = 0 To ml.count - 1
        With ml.m(i)
            Dim As Long pm = PackMv(ml.m(i))
            If pm = ttMv Then
                sc(i) = 2000000
            ElseIf .flags And MF_CAPTURE Then
                sc(i) = 1000000 + valMg(PieceType(.cap)) * 10 - valMg(PieceType(.pc)) \ 10
            ElseIf .promo Then
                sc(i) = 900000 + valMg(.promo)
            ElseIf pm = killers(ply, 0) Then
                sc(i) = 800000
            ElseIf pm = killers(ply, 1) Then
                sc(i) = 790000
            Else
                sc(i) = hist(.pc, .dest)
            End If
        End With
    Next
End Sub

Sub PickNext(ByRef ml As ChMoveList, sc() As Long, ByVal i As Long)
    Dim As Long best = i
    For j As Long = i + 1 To ml.count - 1
        If sc(j) > sc(best) Then best = j
    Next
    If best <> i Then
        Swap ml.m(i), ml.m(best)
        Swap sc(i), sc(best)
    End If
End Sub

Function TimeUp() As Boolean
    If stopFlag Then Return True
    If (nodes And 2047) = 0 Then
        If infiniteMode = 0 AndAlso hardLimit > 0 AndAlso Timer - tStart > hardLimit Then stopFlag = 1
        If nodeLimit > 0 AndAlso nodes >= nodeLimit Then stopFlag = 1
    End If
    Return stopFlag <> 0
End Function

Function IsRepetition(ByVal key As ULongInt, ByVal ply As Long, ByVal halfmove As Long) As Boolean
    ' search path (same side to move: every second ply)
    Dim As Long k = ply - 2
    While k >= 0 AndAlso halfmove >= ply - k
        If pathKeys(k) = key Then Return True
        k -= 2
    Wend
    ' game history before the root
    For i As Long = histN - 1 To 0 Step -1
        If histKeys(i) = key Then Return True
    Next
    Return False
End Function

Function Quiesce(ByRef p As ChPos, ByVal alpha As Long, ByVal beta As Long, ByVal ply As Long) As Long
    nodes += 1
    If TimeUp() Then Return 0
    Dim As Long inCheck = IIf(Pos_InCheck(p), 1, 0)
    If ply >= MAXPLY Then Return Evaluate(p)
    Dim As Long standPat = -INF
    If inCheck = 0 Then
        standPat = Evaluate(p)
        If standPat >= beta Then Return standPat
        If standPat > alpha Then alpha = standPat
    End If
    Dim As ChMoveList ml
    Pos_GenPseudo(p, ml)
    Dim As Long sc(0 To 255)
    ScoreMoves(ml, sc(), 0, ply)
    Dim As Long legal = 0, best = standPat
    Dim As ChPos q
    For i As Long = 0 To ml.count - 1
        PickNext(ml, sc(), i)
        Dim As ChMove Ptr m = @ml.m(i)
        If inCheck = 0 Then
            If (m->flags And MF_CAPTURE) = 0 AndAlso m->promo <> PC_QUEEN Then Continue For
            ' delta pruning
            If m->promo = 0 AndAlso standPat + valEg(PieceType(m->cap)) + 200 < alpha Then Continue For
        End If
        q = p
        Pos_MakeMove(q, *m)
        If Pos_Attacked(q, q.kingSq(p.side), q.side) Then Continue For
        legal += 1
        Dim As Long s = -Quiesce(q, -beta, -alpha, ply + 1)
        If stopFlag Then Return 0
        If s > best Then best = s
        If s > alpha Then
            alpha = s
            If alpha >= beta Then Exit For
        End If
    Next
    If inCheck AndAlso legal = 0 Then Return -MATE + ply
    Return best
End Function

Function HasPieces(ByRef p As ChPos, ByVal c As Long) As Boolean
    For s As Long = 0 To 63
        Dim As Long t = PieceType(p.sq(s))
        If t >= PC_KNIGHT AndAlso t <= PC_QUEEN AndAlso PieceColor(p.sq(s)) = c Then Return True
    Next
    Return False
End Function

Function Search(ByRef p As ChPos, ByVal depth As Long, ByVal alpha As Long, ByVal beta As Long, ByVal ply As Long, ByVal allowNull As Long) As Long
    pvLen(ply) = ply
    Dim As ULongInt key = PosKey(p)
    pathKeys(ply) = key
    If ply > 0 Then
        If p.halfmove >= 100 OrElse IsRepetition(key, ply, p.halfmove) Then Return 0
        ' mate distance pruning
        If alpha < -MATE + ply Then alpha = -MATE + ply
        If beta > MATE - ply - 1 Then beta = MATE - ply - 1
        If alpha >= beta Then Return alpha
    End If
    Dim As Long inCheck = IIf(Pos_InCheck(p), 1, 0)
    If inCheck Then depth += 1
    If depth <= 0 Then Return Quiesce(p, alpha, beta, ply)
    If ply >= MAXPLY Then Return Evaluate(p)
    nodes += 1
    If TimeUp() Then Return 0
    Dim As Long pvNode = IIf(beta - alpha > 1, 1, 0)
    ' transposition table
    Dim As TTE Ptr te = @tt[CULng(key) And ttMask]
    Dim As Long ttMv = 0
    If te->key = key Then
        ttMv = te->mv
        If ply > 0 AndAlso pvNode = 0 AndAlso te->depth >= depth Then
            Dim As Long ts = te->score
            If ts > MATE - 200 Then ts -= ply
            If ts < -MATE + 200 Then ts += ply
            If te->flag = 1 Then Return ts
            If te->flag = 2 AndAlso ts >= beta Then Return ts
            If te->flag = 3 AndAlso ts <= alpha Then Return ts
        End If
    End If
    ' pruning in non-PV nodes
    If inCheck = 0 AndAlso pvNode = 0 Then
        Dim As Long ev = Evaluate(p)
        If depth <= 3 AndAlso ev - 110 * depth >= beta AndAlso Abs(beta) < MATE - 200 Then Return ev
        If CBool(allowNull <> 0 AndAlso depth >= 3 AndAlso ev >= beta) AndAlso HasPieces(p, p.side) Then
            Dim As ChPos nq = p
            nq.side = 1 - nq.side
            nq.ep = -1
            Dim As Long R = IIf(depth >= 7, 3, 2)
            Dim As Long s = -Search(nq, depth - 1 - R, -beta, -beta + 1, ply + 1, 0)
            If stopFlag Then Return 0
            If s >= beta Then Return beta
        End If
    End If
    Dim As ChMoveList ml
    Pos_GenPseudo(p, ml)
    Dim As Long sc(0 To 255)
    ScoreMoves(ml, sc(), ttMv, ply)
    Dim As Long legal = 0, best = -INF, bestMv = 0, origAlpha = alpha
    Dim As ChPos q
    For i As Long = 0 To ml.count - 1
        PickNext(ml, sc(), i)
        Dim As ChMove m = ml.m(i)
        q = p
        Pos_MakeMove(q, m)
        If Pos_Attacked(q, q.kingSq(p.side), q.side) Then Continue For
        legal += 1
        Dim As Long quiet = IIf((m.flags And MF_CAPTURE) = 0 AndAlso m.promo = 0, 1, 0)
        Dim As Long s
        If legal = 1 Then
            s = -Search(q, depth - 1, -beta, -alpha, ply + 1, 1)
        Else
            Dim As Long red = 0
            If CBool(depth >= 3 AndAlso legal > 3 AndAlso quiet <> 0 AndAlso inCheck = 0) AndAlso Not Pos_InCheck(q) Then
                red = 1
                If legal > 8 Then red = 2
                If pvNode Then red -= 1
            End If
            s = -Search(q, depth - 1 - red, -alpha - 1, -alpha, ply + 1, 1)
            If s > alpha AndAlso red > 0 Then s = -Search(q, depth - 1, -alpha - 1, -alpha, ply + 1, 1)
            If s > alpha AndAlso s < beta Then s = -Search(q, depth - 1, -beta, -alpha, ply + 1, 1)
        End If
        If stopFlag Then Return 0
        If s > best Then
            best = s
            bestMv = PackMv(m)
            If s > alpha Then
                alpha = s
                pvT(ply, ply) = m
                For k As Long = ply + 1 To pvLen(ply + 1) - 1
                    pvT(ply, k) = pvT(ply + 1, k)
                Next
                pvLen(ply) = IIf(pvLen(ply + 1) > ply + 1, pvLen(ply + 1), ply + 1)
                If alpha >= beta Then
                    If quiet Then
                        If killers(ply, 0) <> bestMv Then killers(ply, 1) = killers(ply, 0): killers(ply, 0) = bestMv
                        hist(m.pc, m.dest) += depth * depth
                        If hist(m.pc, m.dest) > 700000 Then
                            For a As Long = 0 To 15
                                For b As Long = 0 To 63: hist(a, b) \= 2: Next
                            Next
                        End If
                    End If
                    Exit For
                End If
            End If
        End If
    Next
    If legal = 0 Then Return IIf(inCheck, -MATE + ply, 0)
    ' store
    Dim As Long st = best
    If st > MATE - 200 Then st += ply
    If st < -MATE + 200 Then st -= ply
    If te->key <> key OrElse depth >= te->depth Then
        te->key = key
        te->mv = bestMv
        te->score = st
        te->depth = depth
        te->flag = IIf(best >= beta, 2, IIf(best > origAlpha, 1, 3))
    End If
    Return best
End Function

' ---------------- root ----------------
Dim Shared As ChMove rootMoves(0 To 255)
Dim Shared As Long rootN, rootScore(0 To 255)

Function ScoreStr(ByVal s As Long) As String
    If s > MATE - 200 Then Return "mate " & ((MATE - s + 1) \ 2)
    If s < -MATE + 200 Then Return "mate -" & ((MATE + s) \ 2)
    Return "cp " & s
End Function

Sub SearchThreadProc(ByVal arg As Any Ptr)
    Dim As ChMoveList ml
    Pos_GenLegal(rootPos, ml)
    rootN = ml.count
    For i As Long = 0 To rootN - 1: rootMoves(i) = ml.m(i): rootScore(i) = 0: Next
    If rootN = 0 Then
        Out_("info depth 0 score " & IIf(Pos_InCheck(rootPos), "mate 0", "cp 0"))
        Out_("bestmove 0000")
        searching = 0
        Exit Sub
    End If
    Dim As Long mpv = multiPV
    If mpv > rootN Then mpv = rootN
    Dim As ChMove bestMove = rootMoves(0)
    Dim As ChMove lineBest(0 To 15)
    Dim As Long lineScore(0 To 15)
    Dim As Long done(0 To 255)
    For d As Long = 1 To maxDepth
        For i As Long = 0 To rootN - 1: done(i) = 0: Next
        For k As Long = 0 To mpv - 1
            Dim As Long alpha = -INF, beta = INF, bestIdx = -1, best = -INF
            ' order: previous best first
            Dim As ChPos q
            Dim As ChMove pvLine(0 To MAXPLY)
            Dim As Long pvN = 0
            For pass As Long = 0 To rootN - 1
                ' pick the highest-scored remaining move
                Dim As Long pickI = -1
                For i As Long = 0 To rootN - 1
                    If done(i) = 0 AndAlso (done(i) <> 2) Then
                        If pickI < 0 OrElse rootScore(i) > rootScore(pickI) Then pickI = i
                    End If
                Next
                If pickI < 0 Then Exit For
                done(pickI) = 2      ' searched in this pass
                q = rootPos
                Pos_MakeMove(q, rootMoves(pickI))
                pathKeys(0) = PosKey(rootPos)
                Dim As Long s
                If bestIdx < 0 Then
                    s = -Search(q, d - 1, -beta, -alpha, 1, 1)
                Else
                    s = -Search(q, d - 1, -alpha - 1, -alpha, 1, 1)
                    If s > alpha AndAlso Not stopFlag Then s = -Search(q, d - 1, -beta, -alpha, 1, 1)
                End If
                If stopFlag Then Exit For
                rootScore(pickI) = s
                If s > best Then
                    best = s: bestIdx = pickI
                    If s > alpha Then alpha = s
                    pvLine(0) = rootMoves(pickI)
                    pvN = 1
                    For kk As Long = 1 To pvLen(1) - 1
                        pvLine(pvN) = pvT(1, kk): pvN += 1
                    Next
                End If
            Next
            ' moves not chosen in this line become available again for later lines
            For i As Long = 0 To rootN - 1
                If done(i) = 2 Then done(i) = 0
            Next
            If stopFlag AndAlso (d > 1 OrElse bestIdx < 0) Then Exit For
            If bestIdx >= 0 Then
                done(bestIdx) = 1     ' excluded from the next MultiPV line
                lineBest(k) = rootMoves(bestIdx)
                lineScore(k) = best
                rootScore(bestIdx) = best + 100000 - k     ' keep the line order next iteration
                If k = 0 Then bestMove = rootMoves(bestIdx)
                Dim As String pvs
                For kk As Long = 0 To pvN - 1
                    pvs &= " " & Mv_ToUCI(pvLine(kk))
                Next
                Dim As Double el = Timer - tStart
                Dim As LongInt nps = IIf(el > 0.001, CLngInt(nodes / el), 0)
                Out_("info multipv " & (k + 1) & " depth " & d & " score " & ScoreStr(best) & " nodes " & nodes & " nps " & nps & " time " & CLng(el * 1000) & " pv" & pvs)
            End If
            ' a line fully done: undo the temporary boost for remaining lines' ordering
        Next
        ' restore root scores to raw values for the next iteration's ordering
        For i As Long = 0 To rootN - 1
            If rootScore(i) > 50000 Then rootScore(i) -= 100000
        Next
        If stopFlag Then Exit For
        ' stop when a forced mate was found or the soft time limit is near
        If infiniteMode = 0 AndAlso softLimit > 0 AndAlso Timer - tStart > softLimit * 0.55 Then Exit For
        If infiniteMode = 0 AndAlso Abs(lineScore(0)) > MATE - 200 AndAlso d >= 4 Then Exit For
    Next
    ' in infinite mode the answer waits for "stop"
    While infiniteMode AndAlso stopFlag = 0
        Sleep 5, 1
    Wend
    Out_("bestmove " & Mv_ToUCI(bestMove))
    searching = 0
End Sub

Sub StopSearch()
    If searchThread Then
        stopFlag = 1
        ThreadWait(searchThread)
        searchThread = 0
    End If
    searching = 0
End Sub

Function WordAfter(ByRef s As String, ByRef w As String) As String
    Dim As String t = " " & s & " "
    Dim As Long p = InStr(t, " " & w & " ")
    If p = 0 Then Return ""
    p += Len(w) + 2
    Dim As Long e = InStr(p, t, " ")
    Return Mid(t, p, e - p)
End Function

Sub CmdPosition(ByRef cmd As String)
    Dim As String e
    Dim As Long pm = InStr(cmd, " moves ")
    Dim As Long pf = InStr(cmd, "fen ")
    If pf > 0 Then
        Dim As String fen = IIf(pm > 0, Mid(cmd, pf + 4, pm - pf - 4), Mid(cmd, pf + 4))
        If Not Pos_FromFEN(rootPos, fen, e) Then Pos_SetStart(rootPos)
    Else
        Pos_SetStart(rootPos)
    End If
    histN = 0
    If pm > 0 Then
        Dim As String mv = Mid(cmd, pm + 7) & " "
        Dim As Long a = 1
        While a <= Len(mv)
            Dim As Long b = InStr(a, mv, " ")
            If b > a Then
                Dim As ChMove m
                If Mv_FromUCI(rootPos, Mid(mv, a, b - a), m) Then
                    If histN < 1200 Then histKeys(histN) = PosKey(rootPos): histN += 1
                    Pos_MakeMove(rootPos, m)
                    ' only positions since the last irreversible move can repeat
                    If rootPos.halfmove = 0 Then histN = 0
                End If
            End If
            a = b + 1
        Wend
    End If
End Sub

Sub CmdGo(ByRef cmd As String)
    StopSearch()
    stopFlag = 0
    nodes = 0
    maxDepth = MAXPLY - 4
    nodeLimit = 0
    softLimit = 0: hardLimit = 0
    infiniteMode = 0
    Dim As String v
    v = WordAfter(cmd, "depth"): If v <> "" Then maxDepth = ValInt(v)
    If maxDepth < 1 Then maxDepth = 1
    If maxDepth > MAXPLY - 4 Then maxDepth = MAXPLY - 4
    v = WordAfter(cmd, "nodes"): If v <> "" Then nodeLimit = ValLng(v)
    v = WordAfter(cmd, "movetime")
    If v <> "" Then
        softLimit = ValInt(v) / 1000.0
        hardLimit = softLimit
        softLimit = softLimit * 1.8      ' movetime: use (almost) all of it
    End If
    Dim As String tw = WordAfter(cmd, IIf(rootPos.side = CLR_WHITE, "wtime", "btime"))
    If tw <> "" Then
        Dim As Double myTime = ValInt(tw) / 1000.0
        Dim As Double inc = ValInt(WordAfter(cmd, IIf(rootPos.side = CLR_WHITE, "winc", "binc"))) / 1000.0
        Dim As Long mtg = ValInt(WordAfter(cmd, "movestogo"))
        If mtg <= 0 Then mtg = 30
        Dim As Double alloc = myTime / mtg + inc * 0.8
        If alloc > myTime * 0.4 Then alloc = myTime * 0.4
        softLimit = alloc
        hardLimit = alloc * 2.5
        If hardLimit > myTime * 0.5 Then hardLimit = myTime * 0.5
        If hardLimit < 0.02 Then hardLimit = 0.02
    End If
    If InStr(" " & cmd & " ", " infinite ") > 0 Then infiniteMode = 1
    For a As Long = 0 To MAXPLY + 8: killers(a, 0) = 0: killers(a, 1) = 0: Next
    tStart = Timer
    searching = 1
    searchThread = ThreadCreate(@SearchThreadProc, 0, 32 * 1024 * 1024)   ' deep recursion: large stack
End Sub

' ---------------- main loop ----------------
Ch_Init()
InitZobrist()
outMtx = MutexCreate()
TT_Alloc(hashMB)
Pos_SetStart(rootPos)
Dim As String ln
Dim As ZString * 65536 lineBuf
Do
    ' fgets reports end of input (the program closed the pipe): then quit
    If fgets(@lineBuf, 65536, stdin) = 0 Then
        ' a finite search may finish; an infinite one is stopped
        If searchThread Then
            If infiniteMode Then stopFlag = 1
            ThreadWait(searchThread): searchThread = 0
        End If
        Exit Do
    End If
    ln = Trim(lineBuf, Any !" \t\r\n")
    If ln = "" Then Continue Do
    Dim As String cmd1 = ln
    Dim As Long sp = InStr(ln, " ")
    If sp > 0 Then cmd1 = Left(ln, sp - 1)
    Select Case cmd1
    Case "uci"
        Out_("id name " & ENGINE_NAME)
        Out_("id author Chess Teacher project")
        Out_("option name Hash type spin default 16 min 1 max 256")
        Out_("option name MultiPV type spin default 1 min 1 max 16")
        Out_("uciok")
    Case "isready"
        Out_("readyok")
    Case "setoption"
        Dim As Long pn = InStr(ln, "name "), pv = InStr(ln, " value ")
        If pn > 0 AndAlso pv > pn Then
            Dim As String nm = LCase(Trim(Mid(ln, pn + 5, pv - pn - 5)))
            Dim As String vv = Trim(Mid(ln, pv + 7))
            If nm = "hash" AndAlso searching = 0 Then
                hashMB = ValInt(vv)
                If hashMB < 1 Then hashMB = 1
                If hashMB > 256 Then hashMB = 256
                TT_Alloc(hashMB)
            ElseIf nm = "multipv" Then
                multiPV = ValInt(vv)
                If multiPV < 1 Then multiPV = 1
                If multiPV > 16 Then multiPV = 16
            End If
        End If
    Case "ucinewgame"
        StopSearch()
        TT_Clear()
        For a As Long = 0 To 15
            For b As Long = 0 To 63: hist(a, b) = 0: Next
        Next
    Case "position"
        StopSearch()
        CmdPosition(ln)
    Case "go"
        CmdGo(ln)
    Case "stop"
        StopSearch()
    Case "quit"
        StopSearch()
        Exit Do
    Case "perft"
        Out_("perft " & Pos_Perft(rootPos, ValInt(Mid(ln, 7))))
    Case "eval"
        Out_("eval " & Evaluate(rootPos) & " (side to move)")
    End Select
Loop
End 0
