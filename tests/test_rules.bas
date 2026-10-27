' test_rules.bas - perft on standard reference positions, FEN round trips, SAN, special rules
#include once "../src/rules.bi"
#include once "testutil.bi"

Ch_Init()

Sub PerftCase(ByRef fen As String, ByVal depth As Long, ByVal want As LongInt)
    Dim As ChPos p
    Dim As String e
    If Not Pos_FromFEN(p, fen, e) Then Check(False, "FEN load " & fen & " (" & e & ")"): Exit Sub
    Dim As Double t0 = Timer
    Dim As LongInt got = Pos_Perft(p, depth)
    Check(got = want, "perft(" & depth & ") " & fen & " got " & got & " want " & want)
    Print "  perft " & depth & " = " & got & "  (" & Int((Timer - t0) * 100) / 100 & " s)"
End Sub

' Reference values: Chess Programming Wiki "Perft Results" positions 1-6
PerftCase("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", 4, 197281)
PerftCase("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", 5, 4865609)
PerftCase("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", 3, 97862)
PerftCase("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", 4, 4085603)
PerftCase("8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", 5, 674624)
PerftCase("r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", 4, 422333)
PerftCase("r2q1rk1/pP1p2pp/Q4n2/bbp1p3/Np6/1B3NBn/pPPP1PPP/R3K2R b KQ - 0 1", 4, 422333)
PerftCase("rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", 4, 2103487)
PerftCase("r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10", 4, 3894594)

' FEN round trips
Dim As String fens(0 To 4) = { _
    "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", _
    "rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq e6 0 2", _
    "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", _
    "8/8/8/8/8/8/6k1/4K2R w K - 12 40", _
    "4k3/8/8/8/8/8/8/4K3 b - - 99 120" }
For i As Long = 0 To 4
    Dim As ChPos p
    Dim As String e
    Check(Pos_FromFEN(p, fens(i), e), "load " & fens(i))
    CheckEq(Pos_ToFEN(p), fens(i), "FEN round trip")
Next

' invalid FENs must be rejected with a reason
Dim As String bad(0 To 8) = { _
    "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBN w KQkq - 0 1", _
    "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR x KQkq - 0 1", _
    "8/8/8/8/8/8/8/K7 w - - 0 1", _
    "k7/8/8/8/8/8/8/KK6 w - - 0 1", _
    "Pk6/8/8/8/8/8/8/K7 w - - 0 1", _
    "k7/8/8/8/8/8/8/K6r b - - 0 1", _
    "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq e3 0 1", _
    "rnbqkbn1/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", _
    "kK6/8/8/8/8/8/8/8 w - - 0 1" }
For i As Long = 0 To 8
    Dim As ChPos p
    Dim As String e
    Check(Not Pos_FromFEN(p, bad(i), e) AndAlso e <> "", "reject bad FEN " & bad(i))
Next

' SAN generation and parsing
Sub SanSeq(ByRef fen As String, ByRef moves As String, ByRef wantSans As String)
    Dim As ChPos p
    Dim As String e
    Pos_FromFEN(p, fen, e)
    Dim As String out1, mv
    Dim As Long i = 1
    Dim As String ms = moves & " "
    While i <= Len(ms)
        Dim As Long j = InStr(i, ms, " ")
        mv = Mid(ms, i, j - i)
        i = j + 1
        If mv = "" Then Continue While
        Dim As ChMove m
        If Not Mv_FromSAN(p, mv, m) Then Check(False, "parse SAN " & mv & " in " & Pos_ToFEN(p)): Exit Sub
        out1 &= Mv_ToSAN(p, m) & " "
        Pos_MakeMove(p, m)
    Wend
    CheckEq(RTrim(out1), wantSans, "SAN sequence")
End Sub

SanSeq("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", "e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 0-0 Be7 Re1 b5 Bb3 d6 c3 O-O", "e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O Be7 Re1 b5 Bb3 d6 c3 O-O")
' scholar's mate with check / mate suffixes
SanSeq("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", "e4 e5 Qh5 Nc6 Bc4 Nf6 Qxf7", "e4 e5 Qh5 Nc6 Bc4 Nf6 Qxf7#")
' disambiguation by file, rank, and square; over-specified input accepted
SanSeq("6k1/8/8/8/8/8/4K3/R6R w - - 0 1", "Rad1 Kg7 Rdf1", "Rad1 Kg7 Rdf1")
SanSeq("7k/8/8/8/R7/8/8/R3K3 w - - 0 1", "R1a3", "R1a3")
SanSeq("k7/8/8/8/8/2Q5/8/2Q1Q2K w - - 0 1", "Qc1d2", "Qc1d2")
SanSeq("k7/8/8/8/8/2Q1Q3/8/2Q1K3 w - - 0 1", "Qc1d2", "Q1d2")
SanSeq("k7/8/8/8/8/8/8/1N2KN2 w - - 0 1", "Nbd2", "Nbd2")
' en passant and promotions (all four pieces)
SanSeq("4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 2", "exd6", "exd6")
SanSeq("4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 2", "exd6e.p.", "exd6")
SanSeq("1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1", "a8=Q", "a8=Q")
SanSeq("1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1", "axb8N", "axb8=N")
SanSeq("1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1", "a8=R", "a8=R")
SanSeq("1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1", "axb8=B", "axb8=B")
SanSeq("1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1", "a7b8q", "axb8=Q+")

Scope
    ' "d5" must not be read as a pawn capture; ambiguous "N" moves rejected
    Dim As ChPos p
    Dim As String e
    Dim As ChMove m
    Pos_FromFEN(p, "k7/8/8/8/8/8/8/1N2KN2 w - - 0 1", e)
    Check(Not Mv_FromSAN(p, "Nd2", m), "ambiguous Nd2 rejected")
    Check(Not Mv_FromSAN(p, "Ke3x", m), "garbage rejected")
    Check(Not Mv_FromSAN(p, "Qd2", m), "no queen move rejected")
End Scope

' Castling restrictions
Sub CastleCase(ByRef fen As String, ByRef san As String, ByVal shouldWork As Boolean, ByRef what As String)
    Dim As ChPos p
    Dim As String e
    Dim As ChMove m
    Check(Pos_FromFEN(p, fen, e), "load " & fen)
    Check(Mv_FromSAN(p, san, m) = shouldWork, what)
End Sub
CastleCase("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1", "O-O", True, "short castle allowed")
CastleCase("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1", "O-O-O", True, "long castle allowed")
CastleCase("r3k2r/8/8/8/8/8/8/R3K2R w Qkq - 0 1", "O-O", False, "no right, no castle")
CastleCase("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1", "Kg1", False, "Kg1 is not castling notation")
CastleCase("r3k2r/8/8/8/8/8/5r2/R3K2R w KQkq - 0 1", "O-O", False, "cannot castle through an attacked square")
CastleCase("r3k2r/8/8/8/4r3/8/8/R3K2R w KQkq - 0 1", "O-O", False, "cannot castle out of check")
CastleCase("r3k2r/8/8/8/8/8/6r1/R3K2R w KQkq - 0 1", "O-O", False, "cannot castle into check")
CastleCase("r3k2r/8/8/8/8/8/1r6/R3K2R w KQkq - 0 1", "O-O-O", True, "long castle with b1 attacked is legal")
CastleCase("r3k2r/8/8/8/8/8/8/RN2K2R w KQkq - 0 1", "O-O-O", False, "blocked long castle")

' Rook capture removes castling rights; king move removes both
Scope
    Dim As ChPos p
    Dim As String e
    Dim As ChMove m
    Pos_FromFEN(p, "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1", e)
    Mv_FromSAN(p, "Rxa8+", m): Pos_MakeMove(p, m)
    CheckEq(Pos_ToFEN(p), "R3k2r/8/8/8/8/8/8/4K2R b Kk - 0 1", "castling rights after Rxa8")
End Scope

' En passant must not be allowed if it exposes the king (horizontal pin)
Scope
    Dim As ChPos p
    Dim As String e
    Dim As ChMove m
    Pos_FromFEN(p, "8/8/8/K2pP2r/8/8/8/7k w - d6 0 1", e)
    Check(Not Mv_FromSAN(p, "exd6", m), "pinned en passant rejected")
    ' repetition key ignores an en passant square without a legal capture
    Dim As ChPos a, b
    Pos_FromFEN(a, "8/8/8/K2pP2r/8/8/8/7k w - d6 0 1", e)
    Pos_FromFEN(b, "8/8/8/K2pP2r/8/8/8/7k w - - 0 1", e)
    Check(Pos_RepKey(a) = Pos_RepKey(b), "illegal ep ignored in repetition key")
    Pos_FromFEN(a, "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1", e)
    Pos_FromFEN(b, "4k3/8/8/3pP3/8/8/8/4K3 w - - 0 1", e)
    Check(Pos_RepKey(a) <> Pos_RepKey(b), "legal ep counts in repetition key")
End Scope

' Status: mate, stalemate, dead positions
Sub StatusCase(ByRef fen As String, ByVal want As Long, ByRef what As String)
    Dim As ChPos p
    Dim As String e
    Check(Pos_FromFEN(p, fen, e), "load " & fen & " " & e)
    Check(Pos_Status(p) = want, what & " (status " & Pos_Status(p) & ")")
End Sub
StatusCase("rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3", ST_CHECKMATE, "fool's mate")
StatusCase("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1", ST_STALEMATE, "stalemate")
StatusCase("8/8/4k3/8/8/3K4/8/8 w - - 0 1", ST_DEAD, "K v K")
StatusCase("8/8/4k3/8/8/3KN3/8/8 w - - 0 1", ST_DEAD, "K+N v K")
StatusCase("8/8/4k3/8/8/3KB3/8/8 w - - 0 1", ST_DEAD, "K+B v K")
StatusCase("8/8/4kb2/8/8/3KB3/8/8 w - - 0 1", ST_DEAD, "K+B v K+B same colour")
StatusCase("8/8/4k1b1/8/8/3KB3/8/8 w - - 0 1", ST_NORMAL, "K+B v K+B opposite colours")
StatusCase("8/8/4kn2/8/8/3KN3/8/8 w - - 0 1", ST_NORMAL, "K+N v K+N (helpmate possible)")
StatusCase("8/8/4k3/8/8/3KNN2/8/8 w - - 0 1", ST_NORMAL, "K+NN v K")
StatusCase("8/8/4k3/8/8/3KP3/8/8 w - - 0 1", ST_NORMAL, "K+P v K")

' Timeout adjudication helper (FIDE 6.9)
Scope
    Dim As ChPos p
    Dim As String e
    Pos_FromFEN(p, "8/8/4k3/8/8/3KN3/8/8 w - - 0 1", e)
    Check(Not Pos_CanEverMate(p, CLR_WHITE), "K+N alone cannot mate")
    Pos_FromFEN(p, "8/8/4k3/4p3/8/3KN3/8/8 w - - 0 1", e)
    Check(Pos_CanEverMate(p, CLR_WHITE), "K+N v K+P can mate")
    Check(Pos_CanEverMate(p, CLR_BLACK), "K+P can mate")
    Pos_FromFEN(p, "8/8/4k3/8/8/Q2K4/8/8 w - - 0 1", e)
    Check(Not Pos_CanEverMate(p, CLR_BLACK), "lone king cannot mate")
End Scope

End Test_Finish("test_rules")
