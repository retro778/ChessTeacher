' progress.bi - learning progress (lessons, scores, review dates, missed exercises).
' Stored in <data>/progress.dat with Store_WriteChecked (atomic, checksum, .bak recovery).
#pragma once

Const LS_NEW = 0
Const LS_STARTED = 1
Const LS_DONE = 2
Const LS_TESTEDOUT = 3     ' known from the placement test

Const PASS_SCORE = 70

Type LessonProgress
    id As String
    status As Long
    best As Long           ' best score in percent (-1 = never finished)
    last As Long           ' score of the last attempt
    attempts As Long
    stepAt As Long         ' resume position
    lastDay As Long        ' day number (days since 2000-01-01)
    dueDay As Long         ' recommended review day (0 = none)
End Type

Type MissedItem
    lessonId As String
    stepNo As Long
    day As Long
    box As Long            ' spaced repetition box (1 = review soon)
End Type

Declare Sub Prog_Init(ByRef path As String)
Declare Function Prog_Load() As Long
Declare Function Prog_Save() As Boolean
Declare Function Prog_Get(ByRef lessonId As String) As LessonProgress Ptr
Declare Sub Prog_LessonStarted(ByRef lessonId As String, ByVal stepNo As Long)
Declare Sub Prog_LessonFinished(ByRef lessonId As String, ByVal score As Long)
Declare Sub Prog_TestedOut(ByRef lessonId As String)
Declare Sub Prog_Missed(ByRef lessonId As String, ByVal stepNo As Long)
Declare Sub Prog_Solved(ByRef lessonId As String, ByVal stepNo As Long)
Declare Function Prog_MissedCount() As Long
Declare Function Prog_MissedAt(ByVal i As Long) As MissedItem Ptr
Declare Function Prog_Today() As Long
Declare Function Prog_Serialize() As String
Declare Function Prog_Parse(ByRef content As String) As Long
Declare Sub Prog_Reset()
Declare Function Prog_DayText(ByVal dayNo As Long) As String
