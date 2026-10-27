' planner.bi - daily study plan (GUI-free). The plan for a day is stored in <data>/plan.dat.
#pragma once

Const PI_MISSED = 1       ' exercises missed earlier (spaced review)
Const PI_REVIEW = 2       ' review the graded exercises of a lesson that is due
Const PI_PUZZLES = 3      ' tactics/exercises from studied lessons, weighted to weak areas
Const PI_LESSON = 4       ' the next lesson
Const PI_DRILL = 5        ' opening drill (play the moves of an opening)
Const PI_GAME = 6         ' training game against the computer
Const PI_ANALYSE = 7      ' analyse the last game
Const PI_ENDGAME = 8      ' play out an endgame position from a studied lesson against the engine

Const PLAN_MAXSTEPS = 16

Type PlanItem
    kind As Long
    minutes As Long
    lessonId As String
    level As Long
    opening As Long
    count As Long
    stepLes(0 To PLAN_MAXSTEPS - 1) As String
    stepNo(0 To PLAN_MAXSTEPS - 1) As Long
    done As Long
    extra As String
End Type

Type DayPlan
    day As Long
    minutes As Long
    restDay As Long
    postponed As Long
    n As Long
    items(0 To 15) As PlanItem
End Type

Extern gPlan As DayPlan

Declare Sub Plan_Init(ByRef path As String)
Declare Sub Plan_Build(ByVal minutes As Long)
Declare Function Plan_Load() As Boolean
Declare Function Plan_Save() As Boolean
Declare Function Plan_IsCurrent() As Boolean
Declare Function Plan_MissedDue(les() As String, steps() As Long, ByVal maxN As Long) As Long
Declare Function Plan_DoneCount() As Long
Declare Function Plan_Focus() As String
