' tutor.bi - offline tutor: tactical pattern detection, hints and mistake explanations.
' Works from the rules alone; engine results (best move, evaluations) are optional inputs.
' Texts come from the translation tables (tut.* keys). No user interface here.
#pragma once
#include once "rules.bi"

' mistake categories (also used in course data: lesson "mistakes = ...")
' allowsmate hanging pawn missedmate missedwin fork kingsafety generic

Declare Function Tut_PieceAttacks(ByRef p As ChPos, ByVal from As Long, ByVal target As Long) As Boolean
Declare Function Tut_Attackers(ByRef p As ChPos, ByVal target As Long, ByVal byColor As Long, vals() As Long) As Long
Declare Function Tut_HangingPieces(ByRef p As ChPos, ByVal side As Long, sqs() As Long) As Long
Declare Function Tut_MateInOne(ByRef p As ChPos, ByVal side As Long, ByRef m As ChMove) As Boolean
Declare Function Tut_Motif(ByRef p As ChPos, ByRef m As ChMove) As String
Declare Function Tut_ForkTargets(ByRef after As ChPos, ByVal sq As Long) As Long
Declare Function Tut_PieceName(ByVal pc As Long) As String
Declare Function Tut_Hint(ByVal level As Long, ByRef p As ChPos, ByRef bestUci As String, ByRef pvUci As String) As String
Declare Function Tut_ThreatText(ByRef p As ChPos, ByRef markSq As Long) As String
Declare Function Tut_Explain(ByRef before As ChPos, ByRef userMove As ChMove, ByRef bestUci As String, ByRef replyPv As String, ByVal replyIsMate As Long, ByVal lossCp As Long, ByRef category As String) As String
Declare Function Tut_SanLine(ByRef p As ChPos, ByRef pvUci As String, ByVal maxPlies As Long) As String

' opening plans (data/openings/plans.txt)
Declare Function Tut_LoadOpenings(ByRef path As String) As Long
Declare Function Tut_OpeningFor(ByRef uciMoves As String, ByVal lang As Long, ByRef nm As String, ByRef plan As String) As Boolean
Declare Function Tut_OpeningCount() As Long
Declare Function Tut_OpeningCheck(ByVal i As Long, ByRef problem As String) As Boolean
Declare Function Tut_OpeningMoves(ByVal i As Long) As String
Declare Function Tut_OpeningName(ByVal i As Long, ByVal lang As Long) As String
Declare Function Tut_OpeningPlan(ByVal i As Long, ByVal lang As Long) As String
