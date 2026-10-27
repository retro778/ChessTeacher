' analysis.bi - full-game analysis with a UCI engine (GUI-free, asynchronous: Ana_Poll each frame).
' Move classifications are heuristics (see docs/ANALYSIS.md): they depend on the engine,
' its thinking time and the thresholds below, and are not definitive judgements.
#pragma once
#include once "uci.bi"
#include once "game.bi"

Const ANA_IDLE = 0
Const ANA_RUNNING = 1
Const ANA_DONE = 2
Const ANA_CANCELLED = 3
Const ANA_FAILED = 4

Const CLS_BEST = 0
Const CLS_GOOD = 1
Const CLS_INACCURACY = 2
Const CLS_MISTAKE = 3
Const CLS_BLUNDER = 4

Const PHASE_OPENING = 0
Const PHASE_MIDDLEGAME = 1
Const PHASE_ENDGAME = 2

' thresholds on the mover's winning-chance drop (percentage points, 0..100 scale)
Const DROP_INACCURACY = 6
Const DROP_MISTAKE = 12
Const DROP_BLUNDER = 20

Type AnaMove
    node As Long
    ply As Long
    mover As Long
    san As String
    moveNo As String          ' "12." or "12..."
    evalBefore As Long        ' mover's point of view, centipawns (mate = +/-ANA_MATECP)
    evalAfter As Long
    whiteAfter As Long        ' White's point of view after the move (graph)
    bestUci As String
    bestSan As String
    bestLine As String        ' SAN line of the engine's best continuation
    loss As Long              ' centipawns, clamped to 0..1000
    winDrop As Single
    verdict As Long
    category As String        ' tutor mistake category (mistakes and blunders)
    comment As String         ' explanation in the current language
    missedTactic As Long
    phase As Long
End Type

Const ANA_MATECP = 3000

Type AnaJob
    state As Long
    moveMs As Long
    count As Long             ' number of positions (plies + 1)
    nodeOf(Any) As Long
    score(Any) As Long        ' side to move's point of view
    best(Any) As String       ' best move (UCI) in the position
    pv(Any) As String
    depth(Any) As Long
    idx As Long
    searching As Long
    moves(Any) As AnaMove
    moveN As Long
    startFen As String
    errKey As String
End Type

Declare Sub Ana_Start(ByRef job As AnaJob, ByRef g As ChGame, ByVal moveMs As Long)
Declare Sub Ana_Poll(ByRef job As AnaJob, ByRef e As UciEngine, ByRef g As ChGame)
Declare Sub Ana_Cancel(ByRef job As AnaJob, ByRef e As UciEngine)
Declare Sub Ana_Finish(ByRef job As AnaJob, ByRef g As ChGame)
Declare Function Ana_Progress(ByRef job As AnaJob) As Single
Declare Function Ana_WinChance(ByVal cp As Long) As Single
Declare Function Ana_Phase(ByRef p As ChPos, ByVal ply As Long) As Long
Declare Function Ana_Count(ByRef job As AnaJob, ByVal side As Long, ByVal verdict As Long) As Long
Declare Function Ana_ACPL(ByRef job As AnaJob, ByVal side As Long) As Long
Declare Sub Ana_Annotate(ByRef job As AnaJob, ByRef g As ChGame)
Declare Function Ana_CriticalMoments(ByRef job As AnaJob, idx() As Long, ByVal maxN As Long) As Long
Declare Function Ana_EvalText(ByVal whiteCp As Long) As String
