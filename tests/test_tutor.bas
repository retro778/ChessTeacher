' test_tutor.bas - offline tutor: pattern detection and explanations
#include once "../src/tutor.bi"
#include once "../src/i18n.bi"
#include once "testutil.bi"

Ch_Init()
I18n_Load(ExePath() & "/../data/lang")

Function P(ByRef fen As String) As ChPos
    Dim As ChPos q
    Dim As String e
    If Not Pos_FromFEN(q, fen, e) Then Print "bad fen " & fen & " " & e
    Return q
End Function

' attacks
Scope
    Dim As ChPos q = P("4k3/8/8/3n4/8/8/8/R3K2B w - - 0 1")
    Check(Tut_PieceAttacks(q, Sq_Parse("h1"), Sq_Parse("d5")), "bishop h1 attacks d5")
    Check(Not Tut_PieceAttacks(q, Sq_Parse("a1"), Sq_Parse("d5")), "rook a1 does not attack d5")
    Check(Tut_PieceAttacks(q, Sq_Parse("d5"), Sq_Parse("e3")), "knight d5 attacks e3")
End Scope

' hanging pieces
Scope
    ' black knight d5 attacked by the bishop and undefended
    Dim As ChPos q = P("4k3/8/8/3n4/8/8/8/4K2B b - - 0 1")
    Dim As Long hs(Any)
    Check(Tut_HangingPieces(q, CLR_BLACK, hs()) = 1 AndAlso hs(0) = Sq_Parse("d5"), "undefended knight is hanging")
    ' defended by a pawn and attacked by a bishop of equal value: not hanging
    q = P("4k3/8/4p3/3n4/8/8/8/4K2B b - - 0 1")
    Check(Tut_HangingPieces(q, CLR_BLACK, hs()) = 0, "defended knight attacked by bishop is fine")
    ' queen attacked by a pawn even though defended: hanging
    q = P("4k3/8/3q4/2P1P3/8/8/8/4K3 b - - 0 1")
    Check(Tut_HangingPieces(q, CLR_BLACK, hs()) = 1, "queen attacked by a pawn is in danger")
End Scope

' mate threats
Scope
    ' White threatens Qxf7# (scholar's mate pattern) while Black is to move
    Dim As ChPos q = P("r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5Q2/PPPP1PPP/RNB1K1NR b KQkq - 3 3")
    Dim As ChMove m
    Check(Tut_MateInOne(q, CLR_WHITE, m) AndAlso Mv_ToUCI(m) = "f3f7", "threat Qxf7# found: " & Mv_ToUCI(m))
    Dim As Long mk
    Check(InStr(Tut_ThreatText(q, mk), "f7") > 0 AndAlso mk = Sq_Parse("f7"), "threat text names f7")
    q = P("rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1")
    Check(Not Tut_MateInOne(q, CLR_WHITE, m), "no mate threat after 1.e4")
End Scope

' motifs
Scope
    Dim As ChPos q = P("r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5Q2/PPPP1PPP/RNB1K1NR w KQkq - 3 3")
    Dim As ChMove m
    Mv_FromUCI(q, "f3f7", m): CheckEq(Tut_Motif(q, m), "mate", "Qxf7 is mate")
    q = P("4k3/8/8/3n4/8/8/8/4K2B w - - 0 1")
    Mv_FromUCI(q, "h1d5", m): CheckEq(Tut_Motif(q, m), "winmaterial", "Bxd5 wins a piece")
    ' knight fork of king and rook
    q = P("r3k3/8/8/8/8/8/8/1N2K3 w - - 0 1")
    Mv_FromUCI(q, "b1c3", m): CheckEq(Tut_Motif(q, m), "develop", "Nc3 develops a piece")
    q = P("r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1")
    Mv_FromUCI(q, "b5c7", m): CheckEq(Tut_Motif(q, m), "fork", "Nc7+ forks king and rook")
    q = P("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1")
    Mv_FromUCI(q, "g1f3", m): CheckEq(Tut_Motif(q, m), "develop", "Nf3 develops")
    Mv_FromUCI(q, "e2e4", m): CheckEq(Tut_Motif(q, m), "center", "e4 takes the centre")
End Scope

' explanations
Scope
    I18n_SetLang(LANG_EN)
    Dim As String cat1
    ' 1.f3 e5 2.g4?? allows Qh4#
    Dim As ChPos q = P("rnbqkbnr/pppp1ppp/8/4p3/8/5P2/PPPPP1PP/RNBQKBNR w KQkq - 0 2")
    Dim As ChMove m
    Mv_FromUCI(q, "g2g4", m)
    Dim As String t = Tut_Explain(q, m, "b1c3", "d8h4", 1, 30000, cat1)
    CheckEq(cat1, "allowsmate", "allows mate category")
    Check(InStr(t, "Qh4#") > 0, "explanation shows the mate: " & t)
    ' leaving a knight en prise
    q = P("4k3/4p3/8/8/8/2N5/8/4K3 w - - 0 1")
    Mv_FromUCI(q, "c3d5", m)
    t = Tut_Explain(q, m, "c3e4", "e7d6", 0, 300, cat1)
    ' e7d6 does not capture: generic; try the capturing reply
    t = Tut_Explain(q, m, "c3e4", "e8d7", 0, 300, cat1)
    Check(cat1 = "generic" OrElse cat1 = "hanging", "category set (" & cat1 & ")")
    q = P("4k3/2p5/8/8/8/2N5/8/4K3 w - - 0 1")
    Mv_FromUCI(q, "c3b5", m)
    ' after Nb5 nothing captures; instead test a real hanging case: Nd5?? c7... no; use Nb5 a6? build directly
    q = P("4k3/8/2p5/8/8/2N5/8/4K3 w - - 0 1")
    Mv_FromUCI(q, "c3d5", m)
    t = Tut_Explain(q, m, "c3e4", "c6d5", 0, 300, cat1)
    CheckEq(cat1, "hanging", "hanging piece category")
    Check(InStr(t, "knight") > 0 AndAlso InStr(t, "d5") > 0, "explanation names the knight on d5: " & t)
    I18n_SetLang(LANG_HE)
    t = Tut_Explain(q, m, "c3e4", "c6d5", 0, 300, cat1)
    Check(Len(t) > 10 AndAlso InStr(t, "tut.") = 0, "Hebrew explanation present: " & t)
    ' hints
    I18n_SetLang(LANG_EN)
    q = P("r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5Q2/PPPP1PPP/RNB1K1NR w KQkq - 3 3")
    Dim As String h1 = Tut_Hint(1, q, "f3f7", "f3f7")
    Dim As String h2 = Tut_Hint(2, q, "f3f7", "f3f7")
    Dim As String h4 = Tut_Hint(4, q, "f3f7", "f3f7")
    Check(InStr(h1, "tut.") = 0 AndAlso InStr(LCase(h1), "mate") > 0, "hint 1 mentions mate: " & h1)
    Check(InStr(LCase(h2), "queen") > 0, "hint 2 names the queen: " & h2)
    Check(InStr(h4, "Qxf7#") > 0, "hint 4 gives the move: " & h4)
End Scope

' opening plans
Scope
    Dim As Long n = Tut_LoadOpenings(ExePath() & "/../data/openings/plans.txt")
    Check(n >= 10, "opening plans loaded (" & n & ")")
    For i As Long = 0 To n - 1
        Dim As String pr
        Check(Tut_OpeningCheck(i, pr), "opening " & i & ": " & pr)
    Next
    Dim As String nm, pl
    Check(Tut_OpeningFor("e2e4 e7e5 g1f3 b8c6 f1b5 a7a6", 0, nm, pl) AndAlso InStr(nm, "Spanish") > 0, "Ruy Lopez recognised: " & nm)
    Check(Tut_OpeningFor("e2e4 e7e5 g1f3 b8c6 f1b5", 1, nm, pl) AndAlso InStr(pl, "`") > 0, "Hebrew plan with notation")
    Check(Tut_OpeningFor("e2e4 e7e5 d2d4", 0, nm, pl) AndAlso InStr(nm, "Open Game") > 0, "falls back to the shorter entry")
    Check(Not Tut_OpeningFor("a2a3", 0, nm, pl), "unknown opening")
End Scope

End Test_Finish("test_tutor")
