' game.bi - game record: move tree with variations and comments, results,
' draw rules (claims and automatic), and chess clocks.
#pragma once
#include once "rules.bi"

' How a game ended
Const TERM_NONE = 0
Const TERM_CHECKMATE = 1
Const TERM_STALEMATE = 2
Const TERM_RESIGN = 3
Const TERM_AGREED = 4
Const TERM_REP3 = 5         ' threefold repetition, claimed
Const TERM_FIFTY = 6        ' fifty-move rule, claimed
Const TERM_REP5 = 7         ' fivefold repetition, automatic
Const TERM_MOVES75 = 8      ' seventy-five-move rule, automatic
Const TERM_DEAD = 9         ' dead position (insufficient material)
Const TERM_TIMEOUT = 10     ' flag fell, opponent can mate: loss
Const TERM_TIMEOUT_DRAW = 11 ' flag fell, opponent cannot mate: draw
Const TERM_ABANDONED = 12

Type GameNode
    parent As Long
    firstChild As Long
    nextSibling As Long
    mv As ChMove
    san As String
    comment As String       ' comment after this move (root: game comment)
    nags As String          ' space separated "$n" values
    pos As ChPos            ' position after the move
    key As ULongInt         ' repetition key of pos
    clockMs As Long         ' mover's remaining clock after the move (-1 = unknown)
End Type

Type ChGame
    nodes(Any) As GameNode
    count As Long
    cur As Long
    tagN(Any) As String
    tagV(Any) As String
    tagCount As Long
    result As String
    term As Long
    termSide As Long        ' side that resigned / lost on time (if relevant)
End Type

Declare Sub Game_Init(ByRef g As ChGame, ByRef fen As String = "")
Declare Sub Game_CopyFrom(ByRef dst As ChGame, ByRef src As ChGame)
Declare Function Game_Pos(ByRef g As ChGame) As ChPos Ptr
Declare Function Game_AddMove(ByRef g As ChGame, ByRef m As ChMove) As Long
Declare Function Game_AddMoveMain(ByRef g As ChGame, ByRef m As ChMove) As Long
Declare Sub Game_TruncateAfter(ByRef g As ChGame, ByVal nodeIdx As Long)
Declare Function Game_Back(ByRef g As ChGame) As Boolean
Declare Function Game_Forward(ByRef g As ChGame) As Boolean
Declare Sub Game_GoStart(ByRef g As ChGame)
Declare Sub Game_GoEnd(ByRef g As ChGame)
Declare Sub Game_GoTo(ByRef g As ChGame, ByVal nodeIdx As Long)
Declare Function Game_Ply(ByRef g As ChGame, ByVal nodeIdx As Long) As Long
Declare Function Game_IsMainline(ByRef g As ChGame, ByVal nodeIdx As Long) As Boolean
Declare Function Game_MainlineEnd(ByRef g As ChGame) As Long
Declare Function Game_RepCount(ByRef g As ChGame, ByVal nodeIdx As Long) As Long
Declare Function Game_CanClaimRep3(ByRef g As ChGame) As Boolean
Declare Function Game_CanClaimFifty(ByRef g As ChGame) As Boolean
Declare Function Game_CheckAutoEnd(ByRef g As ChGame) As Long
Declare Sub Game_SetResult(ByRef g As ChGame, ByVal term As Long, ByVal loserSide As Long)
Declare Function Game_ClaimDraw(ByRef g As ChGame) As Boolean
Declare Sub Game_Timeout(ByRef g As ChGame, ByVal flaggedSide As Long)
Declare Function Game_IsOver(ByRef g As ChGame) As Boolean
Declare Function Game_GetTag(ByRef g As ChGame, ByRef nm As String) As String
Declare Sub Game_SetTag(ByRef g As ChGame, ByRef nm As String, ByRef v As String)
Declare Function Game_StartFEN(ByRef g As ChGame) As String
Declare Function Game_PromoteVariation(ByRef g As ChGame, ByVal nodeIdx As Long) As Boolean
Declare Sub Game_DeleteVariation(ByRef g As ChGame, ByVal nodeIdx As Long)
Declare Function Game_MainlineUCI(ByRef g As ChGame, ByVal uptoNode As Long) As String
Declare Function Term_Key(ByVal term As Long) As String

' Chess clock (milliseconds). Fischer increment added after each completed move.
Type ChClock
    enabled As Long
    baseMs As Long
    incMs As Long
    remain(0 To 1) As LongInt
    running As Long         ' side whose clock runs, -1 = stopped
    lastTick As Double
    flagged As Long         ' side whose flag fell, -1 = none
End Type

Declare Sub Clock_Setup(ByRef c As ChClock, ByVal baseMs As Long, ByVal incMs As Long)
Declare Sub Clock_Start(ByRef c As ChClock, ByVal side As Long, ByVal now As Double)
Declare Sub Clock_Stop(ByRef c As ChClock, ByVal now As Double)
Declare Sub Clock_MoveMade(ByRef c As ChClock, ByVal mover As Long, ByVal now As Double)
Declare Function Clock_Update(ByRef c As ChClock, ByVal now As Double) As Long
Declare Function Clock_Format(ByVal ms As LongInt) As String
