' uci.bi - UCI chess engine client (independent of the user interface).
' The engine runs as a separate process; a reader thread queues its output and
' Eng_Poll (called from the main loop) processes it, so the UI never blocks.
' Engine moves are only suggestions: callers validate them with rules.bas.
#pragma once
#include once "proc.bi"
#include once "rules.bi"

Const ENG_OFF = 0
Const ENG_STARTING = 1     ' "uci" sent, waiting for uciok/readyok
Const ENG_READY = 2
Const ENG_THINKING = 3
Const ENG_FAILED = 4

Const ENG_MAXPV = 8

Type EngOption
    nm As String
    typ As String
    def As String
    mn As Long
    mx As Long
End Type

Type EngLine
    valid As Long
    depth As Long
    selDepth As Long
    isMate As Long
    score As Long             ' centipawns or moves to mate, from the side to move
    bound As Long             ' 0 exact, 1 lower bound, 2 upper bound
    nodes As LongInt
    timeMs As Long
    pv As String              ' UCI moves separated by spaces
End Type

Type UciEngine
    path As String
    state As Long
    errKey As String          ' translation key of the last failure
    errDetail As String
    name As String
    author As String
    opts(Any) As EngOption
    optN As Long
    pend(Any) As String       ' "setoption" lines to send after uciok
    pendN As Long
    ph As ProcHandle
    reader As Any Ptr
    mtx As Any Ptr
    q(Any) As String
    qN As Long
    readerDone As Long
    deadline As Double
    stopSent As Long
    stopAt As Double
    searchLimitMs As Long
    lines(1 To ENG_MAXPV) As EngLine
    bestmove As String
    ponder As String
    searchDone As Long        ' bestmove received for the last search
    searchFen As String
    searchSide As Long
    searchCount As Long
    logTail As String         ' last lines (diagnostics, shown in the engine screen)
End Type

Const LIM_MOVETIME = 0
Const LIM_DEPTH = 1
Const LIM_NODES = 2
Const LIM_INFINITE = 3

Declare Function Eng_Start(ByRef e As UciEngine, ByRef progPath As String) As Boolean
Declare Sub Eng_Poll(ByRef e As UciEngine, ByVal now As Double)
Declare Sub Eng_SetOption(ByRef e As UciEngine, ByRef nm As String, ByRef v As String)
Declare Function Eng_HasOption(ByRef e As UciEngine, ByRef nm As String) As Boolean
Declare Function Eng_OptionMax(ByRef e As UciEngine, ByRef nm As String, ByVal def As Long) As Long
Declare Function Eng_OptionMin(ByRef e As UciEngine, ByRef nm As String, ByVal def As Long) As Long
Declare Sub Eng_NewGame(ByRef e As UciEngine)
Declare Function Eng_Go(ByRef e As UciEngine, ByRef fen As String, ByRef moves As String, ByVal limitKind As Long, ByVal limitValue As Long) As Boolean
Declare Function Eng_GoClock(ByRef e As UciEngine, ByRef fen As String, ByRef moves As String, ByVal wtime As LongInt, ByVal btime As LongInt, ByVal winc As Long, ByVal binc As Long) As Boolean
Declare Sub Eng_Stop(ByRef e As UciEngine)
Declare Sub Eng_Quit(ByRef e As UciEngine)
Declare Function Eng_IsReady(ByRef e As UciEngine) As Boolean
Declare Function Eng_IsThinking(ByRef e As UciEngine) As Boolean
Declare Function Eng_WaitState(ByRef e As UciEngine, ByVal wantReady As Long, ByVal timeoutMs As Long) As Boolean
Declare Function Eng_ScoreText(ByRef ln As EngLine, ByVal sideToMove As Long) As String
Declare Function Eng_ScoreWhite(ByRef ln As EngLine, ByVal sideToMove As Long) As Long
Declare Function Eng_PvToSan(ByRef fen As String, ByRef pv As String, ByVal maxMoves As Long) As String
