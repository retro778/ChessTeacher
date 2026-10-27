' progress.bas - learning progress storage
#include once "progress.bi"
#include once "storage.bi"

Dim Shared As LessonProgress pLes(Any)
Dim Shared As Long pLesN
Dim Shared As MissedItem pMiss(Any)
Dim Shared As Long pMissN
Dim Shared As String pPath

Sub Prog_Init(ByRef path As String)
    pPath = path
End Sub

Sub Prog_Reset()
    Erase pLes: pLesN = 0
    Erase pMiss: pMissN = 0
End Sub

' days since 2000-01-01 (calendar arithmetic, no time zones involved)
Private Function DayNumber(ByVal y As Long, ByVal m As Long, ByVal d As Long) As Long
    Dim As Long a = (14 - m) \ 12
    Dim As Long yy = y + 4800 - a, mm = m + 12 * a - 3
    Dim As Long jdn = d + (153 * mm + 2) \ 5 + 365 * yy + yy \ 4 - yy \ 100 + yy \ 400 - 32045
    Return jdn - 2451545
End Function

Function Prog_Today() As Long
    Dim As String s = Date    ' mm-dd-yyyy
    Return DayNumber(ValInt(Mid(s, 7, 4)), ValInt(Left(s, 2)), ValInt(Mid(s, 4, 2)))
End Function

Function Prog_DayText(ByVal dayNo As Long) As String
    ' inverse of DayNumber (Fliegel-Van Flandern)
    Dim As Long l = dayNo + 2451545 + 68569
    Dim As Long n = 4 * l \ 146097
    l = l - (146097 * n + 3) \ 4
    Dim As Long i = 4000 * (l + 1) \ 1461001
    l = l - 1461 * i \ 4 + 31
    Dim As Long j = 80 * l \ 2447
    Dim As Long d = l - 2447 * j \ 80
    l = j \ 11
    Dim As Long m = j + 2 - 12 * l
    Dim As Long y = 100 * (n - 49) + i + l
    Return y & "-" & Right("0" & m, 2) & "-" & Right("0" & d, 2)
End Function

Function Prog_Get(ByRef lessonId As String) As LessonProgress Ptr
    For i As Long = 0 To pLesN - 1
        If pLes(i).id = lessonId Then Return @pLes(i)
    Next
    ReDim Preserve pLes(0 To pLesN)
    pLes(pLesN).id = lessonId
    pLes(pLesN).best = -1
    pLes(pLesN).last = -1
    pLesN += 1
    Return @pLes(pLesN - 1)
End Function

Sub Prog_LessonStarted(ByRef lessonId As String, ByVal stepNo As Long)
    Dim As LessonProgress Ptr lp = Prog_Get(lessonId)
    If lp->status = LS_NEW Then lp->status = LS_STARTED
    lp->stepAt = stepNo
    lp->lastDay = Prog_Today()
End Sub

' Spaced review: weaker results come back sooner.
Sub Prog_LessonFinished(ByRef lessonId As String, ByVal score As Long)
    Dim As LessonProgress Ptr lp = Prog_Get(lessonId)
    lp->attempts += 1
    lp->last = score
    If score > lp->best Then lp->best = score
    If score >= PASS_SCORE Then lp->status = LS_DONE Else If lp->status = LS_NEW Then lp->status = LS_STARTED
    lp->stepAt = 0
    lp->lastDay = Prog_Today()
    Dim As Long gap
    If score < PASS_SCORE Then
        gap = 1
    ElseIf score < 85 Then
        gap = 3
    Else
        gap = 7 * IIf(lp->attempts > 1, 2, 1)
    End If
    lp->dueDay = lp->lastDay + gap
End Sub

Sub Prog_TestedOut(ByRef lessonId As String)
    Dim As LessonProgress Ptr lp = Prog_Get(lessonId)
    If lp->status <> LS_DONE Then lp->status = LS_TESTEDOUT
End Sub

Sub Prog_Missed(ByRef lessonId As String, ByVal stepNo As Long)
    For i As Long = 0 To pMissN - 1
        If pMiss(i).lessonId = lessonId AndAlso pMiss(i).stepNo = stepNo Then
            pMiss(i).box = 1
            pMiss(i).day = Prog_Today()
            Exit Sub
        End If
    Next
    ReDim Preserve pMiss(0 To pMissN)
    pMiss(pMissN).lessonId = lessonId
    pMiss(pMissN).stepNo = stepNo
    pMiss(pMissN).day = Prog_Today()
    pMiss(pMissN).box = 1
    pMissN += 1
End Sub

' A missed exercise solved later moves up one box; after box 4 it is forgotten.
Sub Prog_Solved(ByRef lessonId As String, ByVal stepNo As Long)
    For i As Long = 0 To pMissN - 1
        If pMiss(i).lessonId = lessonId AndAlso pMiss(i).stepNo = stepNo Then
            pMiss(i).box += 1
            pMiss(i).day = Prog_Today()
            If pMiss(i).box > 4 Then
                For k As Long = i To pMissN - 2: pMiss(k) = pMiss(k + 1): Next
                pMissN -= 1
            End If
            Exit Sub
        End If
    Next
End Sub

Function Prog_MissedCount() As Long
    Return pMissN
End Function

Function Prog_MissedAt(ByVal i As Long) As MissedItem Ptr
    If i < 0 OrElse i >= pMissN Then Return 0
    Return @pMiss(i)
End Function

Function Prog_Serialize() As String
    Dim As String s = "chess-teacher-progress 1" & !"\n"
    For i As Long = 0 To pLesN - 1
        ' lessons that were only looked up are not written
        If pLes(i).status = LS_NEW AndAlso pLes(i).attempts = 0 AndAlso pLes(i).stepAt = 0 Then Continue For
        With pLes(i)
            s &= "lesson " & .id & " " & .status & " " & .best & " " & .last & " " & .attempts & " " & .stepAt & " " & .lastDay & " " & .dueDay & !"\n"
        End With
    Next
    For i As Long = 0 To pMissN - 1
        With pMiss(i)
            s &= "missed " & .lessonId & " " & .stepNo & " " & .day & " " & .box & !"\n"
        End With
    Next
    Return s
End Function

' Returns the number of lessons read, -1 if the text is not a progress file.
Function Prog_Parse(ByRef content As String) As Long
    Prog_Reset()
    If Left(content, 22) <> "chess-teacher-progress" Then Return -1
    Dim As Long i = 1, n = 0
    While i <= Len(content)
        Dim As Long j = InStr(i, content, !"\n")
        If j = 0 Then j = Len(content) + 1
        Dim As String ln = Mid(content, i, j - i) & " "
        i = j + 1
        Dim As String w(0 To 8)
        Dim As Long k = 0, a = 1
        While a <= Len(ln) AndAlso k <= 8
            Dim As Long b = InStr(a, ln, " ")
            If b > a Then w(k) = Mid(ln, a, b - a): k += 1
            a = b + 1
        Wend
        If w(0) = "lesson" AndAlso k >= 9 Then
            Dim As LessonProgress Ptr lp = Prog_Get(w(1))
            lp->status = ValInt(w(2)): lp->best = ValInt(w(3)): lp->last = ValInt(w(4))
            lp->attempts = ValInt(w(5)): lp->stepAt = ValInt(w(6)): lp->lastDay = ValInt(w(7))
            lp->dueDay = ValInt(w(8))
            If lp->status < 0 OrElse lp->status > LS_TESTEDOUT Then lp->status = LS_NEW
            n += 1
        ElseIf w(0) = "missed" AndAlso k >= 5 Then
            ReDim Preserve pMiss(0 To pMissN)
            pMiss(pMissN).lessonId = w(1): pMiss(pMissN).stepNo = ValInt(w(2))
            pMiss(pMissN).day = ValInt(w(3)): pMiss(pMissN).box = ValInt(w(4))
            pMissN += 1
        End If
    Wend
    Return n
End Function

' 0 = loaded, 1 = restored from the backup copy, -1 = no (valid) progress file
Function Prog_Load() As Long
    Dim As String c
    Dim As Long r = Store_ReadChecked(pPath, c)
    If r < 0 Then Prog_Reset(): Return -1
    If Prog_Parse(c) < 0 Then Prog_Reset(): Return -1
    Return r
End Function

Function Prog_Save() As Boolean
    If pPath = "" Then Return False
    Return Store_WriteChecked(pPath, Prog_Serialize())
End Function
