' fen.bas - development tool: prints the FEN after the SAN moves given on the command line
#include once "../src/pgn.bi"
Ch_Init()
Dim As ChGame g
Dim As String em
If Not Pgn_ParseOne(Command(), g, em) Then Print "error: " & em: End 1
Game_GoEnd(g)
Print Pos_ToFEN(*Game_Pos(g))
