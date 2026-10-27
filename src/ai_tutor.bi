' ai_tutor.bi - the chess prompt for the optional AI tutor (GUI-free).
' Only these facts are sent: the position (FEN), whose move it is, the learner's colour, the last
' move, the engine's evaluation and best line (when known), and the learner's question.
#pragma once

Type AiContext
    fen As String
    sideToMove As Long        ' 0 white, 1 black
    learnerSide As Long       ' -1 unknown
    lastMove As String        ' e.g. "12...Nf6" or ""
    playedMove As String      ' a move to discuss (report), "" otherwise
    evalText As String        ' engine evaluation from White's view, "" if unknown
    bestLine As String        ' engine's best line in SAN, "" if unknown
End Type

Declare Function AiT_System(ByVal lang As Long) As String
Declare Function AiT_User(ByRef ctx As AiContext, ByRef question As String) As String
Declare Function AiT_Disclosure(ByRef ctx As AiContext) As String
