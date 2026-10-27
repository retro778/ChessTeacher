' opponent.bi - computer opponent levels on top of any UCI engine (GUI-free)
#pragma once
#include once "uci.bi"
#include once "rules.bi"

Const OPP_LEVELS = 10

Const LVM_CHOICE = 0      ' MultiPV search, choose among good-enough moves (human-like mistakes)
Const LVM_ELO = 1         ' engine's own strength limit (UCI_LimitStrength/UCI_Elo)
Const LVM_FULL = 2        ' full strength, time limited

Type OppLevel
    mode As Long
    multiPV As Long
    nodes As Long           ' search budget for LVM_CHOICE
    maxLoss As Long         ' centipawns a chosen move may lose against the best line
    temperature As Long     ' softness of the choice (higher = more varied)
    elo As Long             ' UCI_Elo for LVM_ELO
    moveMs As Long          ' move time for LVM_ELO / LVM_FULL (0 = use the setting)
End Type

Declare Sub Opp_GetLevel(ByVal level As Long, ByRef e As UciEngine, ByRef lv As OppLevel)
Declare Sub Opp_Configure(ByRef e As UciEngine, ByVal level As Long)
Declare Function Opp_StartSearch(ByRef e As UciEngine, ByVal level As Long, ByRef startFen As String, ByRef moves As String, ByVal fullMoveMs As Long) As Boolean
' Playing styles of opponent profiles. They only change which of the level's acceptable candidate
' moves is preferred (never moves outside the level's loss limit); full-strength and UCI_Elo levels
' play the engine's move, so the style has no effect there.
Const STYLE_BALANCED = 0
Const STYLE_ATTACK = 1      ' prefers checks, captures and moves into the opponent's half
Const STYLE_SOLID = 2       ' more consistent choice, likes castling and keeping pieces protected
Const STYLE_SPACE = 3       ' likes central pawn advances and developing pieces

Declare Function Opp_ChooseMove(ByRef e As UciEngine, ByVal level As Long, ByRef rngState As ULong, ByVal style As Long = 0, ByVal curPos As ChPos Ptr = 0) As String
Declare Function Opp_StyleBonus(ByRef p As ChPos, ByRef m As ChMove, ByVal style As Long) As Long
Declare Function Opp_EvalForMover(ByRef e As UciEngine) As Long
Declare Function Opp_LevelDescKey(ByVal level As Long, ByRef e As UciEngine) As String
