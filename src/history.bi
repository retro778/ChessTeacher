' history.bi - activity history, game records, weaknesses and milestones (GUI-free).
' Stored in <data>/history.dat with Store_WriteChecked.
#pragma once

Type HistEntry
    day As Long
    kind As String       ' lesson review puzzles drill game analysis placement rest mistake
    detail As String
    result As String
    extra As String
End Type

Declare Sub Hist_Init(ByRef path As String)
Declare Function Hist_Load() As Long
Declare Function Hist_Save() As Boolean
Declare Sub Hist_Reset()
Declare Sub Hist_Add(ByRef kind As String, ByRef detail As String, ByRef result As String, ByRef extra As String = "")
Declare Function Hist_Count() As Long
Declare Function Hist_At(ByVal i As Long) As HistEntry Ptr
Declare Function Hist_CountKind(ByRef kind As String, ByVal sinceDay As Long) As Long
Declare Function Hist_DoneToday(ByRef kind As String, ByRef detail As String) As Boolean
Declare Function Hist_ActiveDays(ByVal sinceDay As Long) As Long
Declare Function Hist_Weaknesses(cats() As String, counts() As Long, ByVal sinceDay As Long) As Long
Declare Sub Hist_GameStats(ByVal level As Long, ByRef wins As Long, ByRef draws As Long, ByRef losses As Long)
Declare Function Hist_SuggestedLevel(ByVal current As Long) As Long
Declare Function Hist_Serialize() As String
Declare Function Hist_Parse(ByRef content As String) As Long
