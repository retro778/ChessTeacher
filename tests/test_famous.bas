' test_famous.bas - famous game data: legal scores, results, mates, bilingual commentary
#include once "../src/famous.bi"
#include once "../src/storage.bi"
#include once "../src/pgn.bi"
#include once "testutil.bi"

Ch_Init()
Dim As String root = ExePath() & "/.."
Dim As String em
Check(Famous_Load(root & "/data/games", em), "games load: " & em)
Print "  " & Famous_Count() & " games"
Check(Famous_Count() >= 8, "at least 8 games")
Dim As String errs()
Dim As Long ne = Famous_Validate(errs())
For k As Long = 0 To ne - 1
    Print "  " & errs(k)
Next
Check(ne = 0, "all games valid")
' every historical school is represented
Dim As String schools = "|"
For i As Long = 0 To Famous_Count() - 1
    schools &= Famous_Get(i)->school & "|"
Next
Check(InStr(schools, "|romantic|") > 0 AndAlso InStr(schools, "|classical|") > 0 AndAlso InStr(schools, "|hypermodern|") > 0 AndAlso InStr(schools, "|modern|") > 0, "all four schools represented")
' spot checks against the published scores
Dim As ChGame g
Dim As Long o = Famous_Find("opera")
Check(o >= 0 AndAlso Famous_BuildGame(o, g), "opera game builds")
Dim As Long nd = 0, plies = 0
While g.nodes(nd).firstChild >= 0: nd = g.nodes(nd).firstChild: plies += 1: Wend
CheckEq(Str(plies), "33", "opera game: 17 moves (33 half-moves)")
CheckEq(g.nodes(nd).san, "Rd8#", "opera game ends with Rd8#")
CheckEq(Famous_Label(g, nd), "17w", "label of the last move")
Check(Famous_Note(o, "17w", 1) <> "" AndAlso Famous_GuessIdx(o, "16w") >= 0 AndAlso Famous_QuestionIdx(o, "12w") >= 0, "opera notes, guess and question")
Dim As Long c = Famous_Find("century")
Check(c >= 0 AndAlso Famous_BuildGame(c, g), "game of the century builds")
nd = 0: plies = 0
While g.nodes(nd).firstChild >= 0: nd = g.nodes(nd).firstChild: plies += 1: Wend
CheckEq(g.nodes(nd).san, "Rc2#", "game of the century ends with 41...Rc2#")
CheckEq(Str(plies), "82", "game of the century: 82 half-moves")
' the validator notices a wrong score
Dim As Long k = Famous_Find("reti")
Dim As String keep = Famous_Get(k)->moves
Famous_Get(k)->moves = "1.e4 c6 2.d4 d5 3.Nc3 dxe4 4.Nxe4 Nf6 5.Qd3 e5 6.dxe5 Qa5+ 7.Bd2 Qxe5 8.O-O-O Nxe4 9.Qd8+ Kxd8 10.Bg5+ Kc7 11.Bd7# 1-0"
Check(Famous_Validate(errs()) > 0, "an illegal or wrong final move is reported")
Famous_Get(k)->moves = keep
End Test_Finish("test_famous")
