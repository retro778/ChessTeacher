' ai_tutor.bas - prompt texts for the optional AI tutor
#include once "ai_tutor.bi"

Function AiT_System(ByVal lang As Long) As String
    Dim As String s
    s = "You are a friendly chess coach inside the Chess Teacher program, explaining for a learner. "
    s &= "The facts about the position - the board, the engine evaluation and the engine's best line - come from a chess engine and are given to you. "
    s &= "Trust them; do not invent other evaluations, and do not claim that a move is legal or best unless the given facts support it. "
    s &= "If the question cannot be answered from the position, say so briefly. "
    s &= "Write at most 120 words of plain text. Write every chess move and square in standard algebraic notation between backticks, for example `Nf3` or `e4`. "
    s &= "Use **bold** for at most two key words. Do not use headings, tables or code blocks. "
    If lang = 1 Then
        s &= "Answer in Hebrew (moves and squares stay in algebraic notation between backticks)."
    Else
        s &= "Answer in English."
    End If
    Return s
End Function

Private Function SideName(ByVal s As Long) As String
    Return IIf(s = 0, "White", "Black")
End Function

Function AiT_User(ByRef ctx As AiContext, ByRef question As String) As String
    Dim As String u, nl = Chr(10)
    u = "Position (FEN): " & ctx.fen & nl
    u &= "Side to move: " & SideName(ctx.sideToMove) & nl
    If ctx.learnerSide >= 0 Then u &= "The learner plays: " & SideName(ctx.learnerSide) & nl
    If ctx.lastMove <> "" Then u &= "Last move: " & ctx.lastMove & nl
    If ctx.playedMove <> "" Then u &= "Move to discuss: " & ctx.playedMove & nl
    If ctx.evalText <> "" Then u &= "Engine evaluation (White's point of view, in pawns): " & ctx.evalText & nl
    If ctx.bestLine <> "" Then u &= "Engine's best line: " & ctx.bestLine & nl
    If ctx.evalText = "" AndAlso ctx.bestLine = "" Then u &= "No engine analysis is available for this position." & nl
    u &= "Question: " & question
    Return u
End Function

' readable list of what will be sent (shown before the request)
Function AiT_Disclosure(ByRef ctx As AiContext) As String
    Dim As String d = "FEN " & ctx.fen
    If ctx.lastMove <> "" Then d &= "; " & ctx.lastMove
    If ctx.playedMove <> "" Then d &= "; " & ctx.playedMove
    If ctx.evalText <> "" Then d &= "; " & ctx.evalText
    If ctx.bestLine <> "" Then d &= "; " & ctx.bestLine
    Return d
End Function
