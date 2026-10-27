' history.bas - activity history
#include once "history.bi"
#include once "progress.bi"
#include once "storage.bi"

Const HIST_MAX = 5000

Dim Shared As HistEntry hE(Any)
Dim Shared As Long hN
Dim Shared As String hPath

Sub Hist_Init(ByRef path As String)
    hPath = path
End Sub

Sub Hist_Reset()
    Erase hE
    hN = 0
End Sub

Private Function Clean(ByRef s As String) As String
    Dim As String r = s
    For i As Long = 0 To Len(r) - 1
        If r[i] = Asc("|") OrElse r[i] = 10 OrElse r[i] = 13 Then r[i] = Asc(" ")
    Next
    Return r
End Function

Sub Hist_Add(ByRef kind As String, ByRef detail As String, ByRef result As String, ByRef extra As String = "")
    If hN >= HIST_MAX Then
        ' keep the newest entries
        For i As Long = 0 To hN - 1001: hE(i) = hE(i + 1000): Next
        hN -= 1000
    End If
    If hN > UBound(hE) Then ReDim Preserve hE(0 To hN + 64)
    hE(hN).day = Prog_Today()
    hE(hN).kind = Clean(kind)
    hE(hN).detail = Clean(detail)
    hE(hN).result = Clean(result)
    hE(hN).extra = Clean(extra)
    hN += 1
End Sub

Function Hist_Count() As Long
    Return hN
End Function

Function Hist_At(ByVal i As Long) As HistEntry Ptr
    If i < 0 OrElse i >= hN Then Return 0
    Return @hE(i)
End Function

Function Hist_CountKind(ByRef kind As String, ByVal sinceDay As Long) As Long
    Dim As Long n = 0
    For i As Long = 0 To hN - 1
        If hE(i).kind = kind AndAlso hE(i).day >= sinceDay Then n += 1
    Next
    Return n
End Function

Function Hist_DoneToday(ByRef kind As String, ByRef detail As String) As Boolean
    Dim As Long t = Prog_Today()
    For i As Long = hN - 1 To 0 Step -1
        If hE(i).day < t Then Exit For
        If hE(i).kind = kind AndAlso (detail = "" OrElse hE(i).detail = detail) Then Return True
    Next
    Return False
End Function

' days with any learning activity (rest days and recorded mistakes do not count)
Function Hist_ActiveDays(ByVal sinceDay As Long) As Long
    Dim As Long n = 0, lastDay = -1
    For i As Long = 0 To hN - 1
        If hE(i).day < sinceDay OrElse hE(i).kind = "rest" OrElse hE(i).kind = "mistake" Then Continue For
        If hE(i).day <> lastDay Then n += 1: lastDay = hE(i).day
    Next
    Return n
End Function

' mistake categories recorded from games and exercises, most frequent first
Function Hist_Weaknesses(cats() As String, counts() As Long, ByVal sinceDay As Long) As Long
    Dim As Long n = 0
    ReDim cats(0 To 15): ReDim counts(0 To 15)
    For i As Long = 0 To hN - 1
        If hE(i).kind <> "mistake" OrElse hE(i).day < sinceDay Then Continue For
        Dim As Long k = -1
        For j As Long = 0 To n - 1
            If cats(j) = hE(i).detail Then k = j: Exit For
        Next
        If k < 0 AndAlso n <= 15 Then k = n: cats(n) = hE(i).detail: counts(n) = 0: n += 1
        If k >= 0 Then counts(k) += 1
    Next
    For a As Long = 1 To n - 1
        Dim As Long b = a
        While b > 0 AndAlso counts(b - 1) < counts(b)
            Swap counts(b - 1), counts(b): Swap cats(b - 1), cats(b)
            b -= 1
        Wend
    Next
    Return n
End Function

' results of the player's games against the computer (level 0 = all levels)
Sub Hist_GameStats(ByVal level As Long, ByRef wins As Long, ByRef draws As Long, ByRef losses As Long)
    wins = 0: draws = 0: losses = 0
    For i As Long = 0 To hN - 1
        If hE(i).kind <> "game" OrElse Left(hE(i).detail, 7) <> "engine " Then Continue For
        If level > 0 AndAlso ValInt(Mid(hE(i).detail, 8)) <> level Then Continue For
        Select Case hE(i).result
        Case "win": wins += 1
        Case "draw": draws += 1
        Case "loss": losses += 1
        End Select
    Next
End Sub

' Adapts the computer level to recent results: two wins in the last three games at the current
' level suggest the next level, two losses the previous one.
Function Hist_SuggestedLevel(ByVal current As Long) As Long
    Dim As Long w = 0, l = 0, seen = 0
    For i As Long = hN - 1 To 0 Step -1
        If hE(i).kind <> "game" OrElse Left(hE(i).detail, 7) <> "engine " Then Continue For
        If ValInt(Mid(hE(i).detail, 8)) <> current Then Exit For
        If hE(i).result = "win" Then w += 1
        If hE(i).result = "loss" Then l += 1
        seen += 1
        If seen >= 3 Then Exit For
    Next
    If w >= 2 AndAlso current < 10 Then Return current + 1
    If l >= 2 AndAlso current > 1 Then Return current - 1
    Return current
End Function

Function Hist_Serialize() As String
    Dim As String s = "chess-teacher-history 1" & !"\n"
    For i As Long = 0 To hN - 1
        With hE(i)
            s &= .day & "|" & .kind & "|" & .detail & "|" & .result & "|" & .extra & !"\n"
        End With
    Next
    Return s
End Function

Function Hist_Parse(ByRef content As String) As Long
    Hist_Reset()
    If Left(content, 21) <> "chess-teacher-history" Then Return -1
    Dim As Long i = InStr(content, !"\n") + 1
    While i <= Len(content)
        Dim As Long j = InStr(i, content, !"\n")
        If j = 0 Then j = Len(content) + 1
        Dim As String ln = Mid(content, i, j - i)
        i = j + 1
        Dim As String f(0 To 4)
        Dim As Long a = 1, k = 0
        While k <= 4
            Dim As Long b = InStr(a, ln, "|")
            If b = 0 Then f(k) = Mid(ln, a): k += 1: Exit While
            f(k) = Mid(ln, a, b - a): k += 1
            a = b + 1
        Wend
        If k >= 4 AndAlso f(1) <> "" Then
            If hN > UBound(hE) Then ReDim Preserve hE(0 To hN + 64)
            hE(hN).day = ValInt(f(0)): hE(hN).kind = f(1): hE(hN).detail = f(2)
            hE(hN).result = f(3): hE(hN).extra = f(4)
            hN += 1
        End If
    Wend
    Return hN
End Function

Function Hist_Load() As Long
    Dim As String c
    Dim As Long r = Store_ReadChecked(hPath, c)
    If r < 0 OrElse Hist_Parse(c) < 0 Then Hist_Reset(): Return -1
    Return r
End Function

Function Hist_Save() As Boolean
    If hPath = "" Then Return False
    Return Store_WriteChecked(hPath, Hist_Serialize())
End Function
