' match.bas - plays games between two UCI engines through the program's own UCI client.
' Usage: match ENGINE_A ENGINE_B GAMES MOVETIME_MS ["A options"] ["B options"]
'   options: "name=value;name=value" sent as setoption after the handshake
' Every move is validated with rules.bas; game end uses game.bas (mate, stalemate, draws).
#include once "../src/uci.bi"
#include once "../src/game.bi"
#include once "../src/opponent.bi"

Ch_Init()
Dim As String pa = Command(1), pb = Command(2)
Dim As Long games = ValInt(Command(3)), mt = ValInt(Command(4))
Dim As String oa = Command(5), ob = Command(6)
If games <= 0 Then games = 2
If mt <= 0 Then mt = 200

' "level=N" in the options plays with the program's opponent levels instead
Function LevelOf(ByRef o As String) As Long
    Dim As Long p = InStr(o, "level=")
    If p = 0 Then Return 0
    Return ValInt(Mid(o, p + 6))
End Function

Sub ApplyOpts(ByRef e As UciEngine, ByRef o As String)
    Dim As String s = o & ";"
    Dim As Long a = 1
    While a < Len(s)
        Dim As Long b = InStr(a, s, ";")
        Dim As String kv = Mid(s, a, b - a)
        Dim As Long q = InStr(kv, "=")
        If q > 0 Then Eng_SetOption(e, Left(kv, q - 1), Mid(kv, q + 1))
        a = b + 1
    Wend
End Sub

' a few balanced openings so the games differ
Dim As String openings(0 To 7) = {"e2e4 e7e5", "d2d4 d7d5", "c2c4 e7e5", "e2e4 c7c5", "d2d4 g8f6", "e2e4 e7e6", "g1f3 d7d5", "e2e4 c7c6"}
Dim As UciEngine ea, eb
If Not Eng_Start(ea, pa) OrElse Not Eng_WaitState(ea, 1, 10000) Then Print "engine A failed: " & ea.errKey: End 1
If Not Eng_Start(eb, pb) OrElse Not Eng_WaitState(eb, 1, 10000) Then Print "engine B failed: " & eb.errKey: End 1
ApplyOpts(ea, oa): ApplyOpts(eb, ob)
Dim As Long lvA = LevelOf(oa), lvB = LevelOf(ob)
If lvA Then Opp_Configure(ea, lvA)
If lvB Then Opp_Configure(eb, lvB)
Dim As ULong rng = 99991
Print "A: " & ea.name & " [" & oa & "]   B: " & eb.name & " [" & ob & "]   " & mt & " ms/move"
Dim As Single scoreA = 0
Dim As Long illegal = 0
For gi As Long = 0 To games - 1
    Dim As ChGame g
    Game_Init(g)
    Dim As String op = openings((gi \ 2) Mod 8) & " "
    Dim As Long a = 1
    While a < Len(op)
        Dim As Long b = InStr(a, op, " ")
        Dim As ChMove m
        Mv_FromUCI(*Game_Pos(g), Mid(op, a, b - a), m)
        Game_AddMove(g, m)
        a = b + 1
    Wend
    Dim As Long aWhite = IIf(gi Mod 2 = 0, 1, 0)
    Eng_NewGame(ea): Eng_NewGame(eb)
    Do
        If Game_CheckAutoEnd(g) <> TERM_NONE Then Exit Do
        If Game_CanClaimRep3(g) OrElse Game_CanClaimFifty(g) Then Game_ClaimDraw(g): Exit Do
        Dim As Long stm = Game_Pos(g)->side
        Dim As UciEngine Ptr e = IIf((stm = CLR_WHITE) = CBool(aWhite), @ea, @eb)
        Dim As Long lv = IIf(e = @ea, lvA, lvB)
        If lv Then
            Opp_StartSearch(*e, lv, Game_StartFEN(g), Game_MainlineUCI(g, g.cur), mt)
        Else
            Eng_Go(*e, Game_StartFEN(g), Game_MainlineUCI(g, g.cur), LIM_MOVETIME, mt)
        End If
        Dim As Double t0 = Timer
        Do
            Eng_Poll(*e, Timer)
            If e->searchDone OrElse e->state = ENG_FAILED Then Exit Do
            Sleep 2, 1
        Loop
        Dim As ChMove m
        Dim As String chosen = IIf(lv, Opp_ChooseMove(*e, lv, rng), e->bestmove)
        If e->state = ENG_FAILED OrElse Not Mv_FromUCI(*Game_Pos(g), chosen, m) Then
            illegal += 1
            Print "  illegal/failed move '" & e->bestmove & "' by " & e->name & " " & e->errKey
            Game_SetResult(g, TERM_ABANDONED, stm)
            Exit Do
        End If
        Game_AddMove(g, m)
        If Game_Ply(g, g.cur) > 400 Then Game_SetResult(g, TERM_AGREED, -1): Exit Do
    Loop
    Dim As Single sA
    Select Case g.result
    Case "1-0": sA = IIf(aWhite, 1, 0)
    Case "0-1": sA = IIf(aWhite, 0, 1)
    Case Else: sA = 0.5
    End Select
    scoreA += sA
    Print "  game " & (gi + 1) & ": " & g.result & " (" & Game_Ply(g, g.cur) & " plies, A " & IIf(aWhite, "white", "black") & ")  A total " & scoreA
Next
Print "RESULT A " & scoreA & " / " & games & "   illegal moves: " & illegal
Eng_Quit(ea): Eng_Quit(eb)
End 0
