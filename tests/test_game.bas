' test_game.bas - draw rules, results, clocks, variations, PGN round trips
#include once "../src/pgn.bi"
#include once "testutil.bi"

Ch_Init()

Sub PlaySan(ByRef g As ChGame, ByRef moves As String)
    Dim As String ms = moves & " "
    Dim As Long i = 1
    While i <= Len(ms)
        Dim As Long j = InStr(i, ms, " ")
        Dim As String mv = Mid(ms, i, j - i)
        i = j + 1
        If mv = "" Then Continue While
        Dim As ChMove m
        If Not Mv_FromSAN(*Game_Pos(g), mv, m) Then Check(False, "move " & mv): Exit Sub
        Game_AddMove(g, m)
        Game_CheckAutoEnd(g)
    Wend
End Sub

' --- threefold repetition (claim) and fivefold (automatic)
Scope
    Dim As ChGame g
    Game_Init(g)
    PlaySan(g, "Nf3 Nf6 Ng1 Ng8")
    Check(Not Game_CanClaimRep3(g), "2nd occurrence: no claim")
    PlaySan(g, "Nf3 Nf6 Ng1 Ng8")
    Check(Game_RepCount(g, g.cur) = 3, "start position occurred 3 times")
    Check(Game_CanClaimRep3(g), "3rd occurrence: claim allowed")
    Check(g.term = TERM_NONE, "threefold is not automatic")
    PlaySan(g, "Nf3 Nf6 Ng1 Ng8")
    Check(g.term = TERM_NONE, "4th occurrence: not automatic")
    PlaySan(g, "Nf3 Nf6 Ng1 Ng8")
    Check(g.term = TERM_REP5, "5th occurrence: automatic draw")
    CheckEq(g.result, "1/2-1/2", "fivefold result")
End Scope

' --- castling rights make positions different
Scope
    Dim As ChGame g
    Game_Init(g, "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")
    PlaySan(g, "Ke2 Ke7 Ke1 Ke8 Ke2 Ke7 Ke1 Ke8")
    ' after Ke2 the rights are gone: the start position (with rights) occurred only once
    Check(Game_RepCount(g, g.cur) = 2, "lost castling rights: position counted from first loss (" & Game_RepCount(g, g.cur) & ")")
End Scope

' --- 50-move claim and 75-move automatic draw
Scope
    Dim As ChGame g
    Game_Init(g, "8/8/4k3/8/8/8/R7/4K3 w - - 98 80")
    Check(Not Game_CanClaimFifty(g), "98 halfmoves: no claim")
    PlaySan(g, "Ra3 Kd6")
    Check(Game_CanClaimFifty(g), "100 halfmoves: claim allowed")
    Check(Game_ClaimDraw(g) AndAlso g.term = TERM_FIFTY, "fifty-move claim recorded")
    Game_Init(g, "8/8/4k3/8/8/8/R7/4K3 w - - 148 90")
    PlaySan(g, "Ra3 Kd6")
    Check(g.term = TERM_MOVES75, "150 halfmoves: automatic draw")
    ' a mating 150th half-move wins instead (FIDE 9.6.2)
    Game_Init(g, "7k/8/6K1/8/8/8/8/R7 b - - 148 90")
    PlaySan(g, "Kg8 Ra8#")
    Check(g.term = TERM_CHECKMATE AndAlso g.result = "1-0", "checkmate takes precedence over 75-move rule")
End Scope

' --- stalemate / dead position / mate results
Scope
    Dim As ChGame g
    Game_Init(g, "7k/8/4Q1K1/8/8/8/8/8 w - - 0 1")
    PlaySan(g, "Qf7")
    Check(g.term = TERM_STALEMATE AndAlso g.result = "1/2-1/2", "stalemate is a draw")
    Game_Init(g, "8/8/4k3/8/8/3K4/4p3/3N4 w - - 0 1")
    PlaySan(g, "Kxe2")
    Check(g.term = TERM_DEAD, "capture leaving K+N v K is a dead position")
End Scope

' --- timeout adjudication
Scope
    Dim As ChGame g
    Game_Init(g, "8/8/4k3/8/8/3KN3/8/8 b - - 0 1")
    Game_Timeout(g, CLR_BLACK)
    Check(g.term = TERM_TIMEOUT_DRAW AndAlso g.result = "1/2-1/2", "flag fall vs lone K+N is a draw")
    Game_Init(g, "8/8/4k3/8/8/3KR3/8/8 b - - 0 1")
    Game_Timeout(g, CLR_BLACK)
    Check(g.term = TERM_TIMEOUT AndAlso g.result = "1-0", "flag fall vs K+R loses")
End Scope

' --- clock with increment
Scope
    Dim As ChClock c
    Clock_Setup(c, 60000, 2000)
    Clock_Start(c, CLR_WHITE, 100.0)
    Clock_MoveMade(c, CLR_WHITE, 105.0)   ' white used 5 s, +2 s
    Check(c.remain(0) = 57000, "white clock after move (" & c.remain(0) & ")")
    Check(c.running = CLR_BLACK, "black clock runs")
    Check(Clock_Update(c, 165.5) = CLR_BLACK, "black flag falls after 60 s")
    Check(c.remain(1) = 0, "flag at zero")
    CheckEq(Clock_Format(57000), "0:57", "clock format")
    CheckEq(Clock_Format(9300), "0:09.3", "clock format tenths")
    CheckEq(Clock_Format(3723000), "1:02:03", "clock format hours")
End Scope

' --- variations: add, promote, delete
Scope
    Dim As ChGame g
    Game_Init(g)
    PlaySan(g, "e4 e5")
    Game_Back(g)
    PlaySan(g, "c5")
    Dim As Long sic = g.cur
    Check(Not Game_IsMainline(g, sic), "c5 is a variation")
    Game_PromoteVariation(g, sic)
    Check(Game_IsMainline(g, sic), "c5 promoted to main line")
    Game_DeleteVariation(g, sic)
    Check(g.cur = 1, "after deleting the current variation, cur goes to its parent")
    CheckEq(g.nodes(g.nodes(1).firstChild).san, "e5", "e5 remains")
End Scope

' --- PGN round trips
Dim As String pgn1 = _
    "[Event ""Casual game""]" & !"\n" & _
    "[Site ""London ENG""]" & !"\n" & _
    "[Date ""1851.06.21""]" & !"\n" & _
    "[Round ""?""]" & !"\n" & _
    "[White ""Anderssen, Adolf""]" & !"\n" & _
    "[Black ""Kieseritzky, Lionel""]" & !"\n" & _
    "[Result ""1-0""]" & !"\n" & !"\n" & _
    "1.e4 e5 2.f4 exf4 3.Bc4 Qh4+ 4.Kf1 b5 5.Bxb5 Nf6 6.Nf3 Qh6 7.d3 Nh5 8.Nh4 Qg5" & !"\n" & _
    "9.Nf5 c6 10.g4 Nf6 11.Rg1 cxb5 12.h4 Qg6 13.h5 Qg5 14.Qf3 Ng8 15.Bxf4 Qf6" & !"\n" & _
    "16.Nc3 Bc5 17.Nd5 Qxb2 18.Bd6 Bxg1 19.e5 Qxa1+ 20.Ke2 Na6 21.Nxg7+ Kd8 22.Qf6+" & !"\n" & _
    "Nxf6 23.Be7# 1-0" & !"\n"

Scope
    Dim As ChGame g
    Dim As String e
    Check(Pgn_ParseOne(pgn1, g, e), "parse Immortal Game " & e)
    Game_GoEnd(g)
    Check(g.term = TERM_CHECKMATE AndAlso g.result = "1-0", "Immortal Game ends in mate")
    Check(Game_Ply(g, g.cur) = 45, "45 plies")
    CheckEq(Pgn_Export(g), pgn1, "PGN export identical")
End Scope

Dim As String pgn2 = _
    "[Event ""Test""]" & !"\n" & "[Site ""?""]" & !"\n" & "[Date ""????.??.??""]" & !"\n" & _
    "[Round ""?""]" & !"\n" & "[White ""A""]" & !"\n" & "[Black ""B""]" & !"\n" & _
    "[Result ""*""]" & !"\n" & !"\n" & _
    "{Game comment} 1.e4 $1 {Best by test} 1...e5 (1...c5 2.Nf3 (2.c3 d5) 2...d6) (1...e6) 2.Nf3" & !"\n" & _
    "Nc6 *" & !"\n"
Scope
    Dim As ChGame g
    Dim As String e
    Check(Pgn_ParseOne(pgn2, g, e), "parse variations " & e)
    Dim As String out1 = Pgn_Export(g)
    Dim As ChGame g2
    Check(Pgn_ParseOne(out1, g2, e), "re-parse exported PGN " & e)
    CheckEq(Pgn_Export(g2), out1, "variation PGN round trip stable")
    Check(InStr(out1, "(1...c5 2.Nf3 (2.c3 d5) 2...d6) (1...e6)") > 0, "nested variations exported: " & out1)
    Check(InStr(out1, "1.e4 $1 {Best by test} 1...e5") > 0, "NAG and comment exported")
    CheckEq(g.nodes(0).comment, "Game comment", "game comment")
End Scope

' FEN-tag games, glued move numbers, annotation suffixes, multiple games in one file
Scope
    Dim As String txt = _
        "[Event ""A""]" & !"\n" & "[SetUp ""1""]" & !"\n" & "[FEN ""4k3/8/8/8/8/8/4P3/4K3 w - - 0 1""]" & !"\n\n" & _
        "1.e4!? Kd7 2.e5?! Ke6 *" & !"\n\n" & _
        "[Event ""B""]" & !"\n\n" & "1. d4 d5 2. c4 1/2-1/2" & !"\n"
    Dim As String ch()
    Dim As Long n = Pgn_Split(txt, ch())
    Check(n = 2, "two games split (" & n & ")")
    Dim As ChGame g
    Dim As String e
    Check(Pgn_ParseOne(ch(0), g, e), "parse FEN game " & e)
    Game_GoEnd(g)
    Check(Game_Ply(g, g.cur) = 4, "FEN game plies")
    CheckEq(g.nodes(1).nags, "$5", "!? to $5")
    Check(Pgn_ParseOne(ch(1), g, e), "parse 2nd game " & e)
    CheckEq(g.result, "1/2-1/2", "draw result")
    ' illegal move is reported
    Check(Not Pgn_ParseOne("1.e4 e5 2.Ke3 *", g, e) AndAlso InStr(e, "Ke3") > 0, "illegal move rejected: " & e)
End Scope

End Test_Finish("test_game")
