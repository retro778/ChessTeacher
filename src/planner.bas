' planner.bas - builds and stores the daily study plan
#include once "planner.bi"
#include once "progress.bi"
#include once "history.bi"
#include once "course.bi"
#include once "tutor.bi"
#include once "storage.bi"

Dim Shared gPlan As DayPlan
Dim Shared As String planPath

Sub Plan_Init(ByRef path As String)
    planPath = path
End Sub

Function Plan_IsCurrent() As Boolean
    Return gPlan.day = Prog_Today() AndAlso (gPlan.n > 0 OrElse gPlan.restDay <> 0 OrElse gPlan.postponed <> 0)
End Function

Function Plan_DoneCount() As Long
    Dim As Long n = 0
    For i As Long = 0 To gPlan.n - 1
        If gPlan.items(i).done Then n += 1
    Next
    Return n
End Function

' the weakness to focus on: the most frequent mistake category of the last 30 days
Function Plan_Focus() As String
    Dim As String cats()
    Dim As Long cnt()
    If Hist_Weaknesses(cats(), cnt(), Prog_Today() - 30) > 0 Then Return cats(0)
    Return ""
End Function

' missed exercises whose review is due: box 1 after 1 day, box 2 after 3, box 3 after 7, box 4 after 14
Function Plan_MissedDue(les() As String, steps() As Long, ByVal maxN As Long) As Long
    Dim As Long gaps(1 To 4) = {1, 3, 7, 14}
    Dim As Long n = 0, today = Prog_Today()
    ReDim les(0 To maxN): ReDim steps(0 To maxN)
    For i As Long = 0 To Prog_MissedCount() - 1
        Dim As MissedItem Ptr mi = Prog_MissedAt(i)
        Dim As Long bx = mi->box
        If bx < 1 Then bx = 1
        If bx > 4 Then bx = 4
        If mi->day + gaps(bx) <= today AndAlso Course_FindLesson(mi->lessonId) >= 0 Then
            If n < maxN Then les(n) = mi->lessonId: steps(n) = mi->stepNo: n += 1
        End If
    Next
    Return n
End Function

Private Sub AddItem(ByVal kind As Long, ByVal minutes As Long, ByRef used As Long)
    If gPlan.n >= 16 Then Exit Sub
    Dim As PlanItem blank
    gPlan.items(gPlan.n) = blank
    gPlan.items(gPlan.n).kind = kind
    gPlan.items(gPlan.n).minutes = minutes
    gPlan.items(gPlan.n).opening = -1
    gPlan.n += 1
    used += minutes
End Sub

Private Function LessonStudied(ByVal li As Long) As Boolean
    Dim As Long st = Prog_Get(Course_Lesson(li)->id)->status
    Return st = LS_DONE OrElse st = LS_TESTEDOUT OrElse st = LS_STARTED
End Function

' graded move exercises from studied lessons; lessons that teach the focus weakness come first
Private Function PickPuzzles(ByRef it As PlanItem, ByVal want As Long, ByRef focus As String) As Long
    Dim As String les(0 To 199)
    Dim As Long stp(0 To 199), pri(0 To 199), n = 0
    For li As Long = 0 To Course_LessonCount() - 1
        Dim As CourseLesson Ptr L = Course_Lesson(li)
        If L->moduleId = "PLACE" OrElse Not LessonStudied(li) Then Continue For
        Dim As Long boost = IIf(focus <> "" AndAlso InStr(" " & L->mistakes & " ", " " & focus & " ") > 0, 1000, 0)
        Dim As LessonProgress Ptr lp = Prog_Get(L->id)
        Dim As Long weak = IIf(lp->best >= 0, 100 - lp->best, 50)
        For s As Long = 0 To L->stepCount - 1
            Dim As CourseStep Ptr st = Course_Step(li, s)
            If st->kind <> STEP_MOVE OrElse st->graded = 0 OrElse n >= 200 Then Continue For
            les(n) = L->id: stp(n) = s
            ' priority: focus lessons, weaker lessons, and a daily rotation for variety
            pri(n) = boost + weak + ((s * 37 + li * 11 + Prog_Today() * 7) Mod 60)
            n += 1
        Next
    Next
    ' choose the highest priorities
    Dim As Long got = 0
    For k As Long = 1 To want
        Dim As Long bi = -1
        For i As Long = 0 To n - 1
            If pri(i) >= 0 AndAlso (bi < 0 OrElse pri(i) > pri(bi)) Then bi = i
        Next
        If bi < 0 OrElse got >= PLAN_MAXSTEPS Then Exit For
        it.stepLes(got) = les(bi): it.stepNo(got) = stp(bi)
        pri(bi) = -1
        got += 1
    Next
    it.count = got
    Return got
End Function

Sub Plan_Build(ByVal minutes As Long)
    gPlan.day = Prog_Today()
    gPlan.minutes = minutes
    gPlan.restDay = 0
    gPlan.postponed = 0
    gPlan.n = 0
    Dim As Long used = 0
    Dim As String focus = Plan_Focus()
    ' 1. missed exercises that are due
    Dim As String ml()
    Dim As Long ms()
    Dim As Long nm = Plan_MissedDue(ml(), ms(), IIf(minutes >= 30, 8, IIf(minutes >= 20, 5, 3)))
    If nm > 0 Then
        AddItem(PI_MISSED, nm, used)
        With gPlan.items(gPlan.n - 1)
            For i As Long = 0 To nm - 1: .stepLes(i) = ml(i): .stepNo(i) = ms(i): Next
            .count = nm
        End With
    End If
    ' 2. a lesson whose review is due
    Dim As Long today = Prog_Today(), reviews = 0
    For li As Long = 0 To Course_LessonCount() - 1
        Dim As CourseLesson Ptr L = Course_Lesson(li)
        If L->moduleId = "PLACE" Then Continue For
        Dim As LessonProgress Ptr lp = Prog_Get(L->id)
        If lp->status = LS_DONE AndAlso lp->dueDay > 0 AndAlso lp->dueDay <= today Then
            Dim As Long rvm = IIf(minutes >= 30, 4, 3)
            If reviews >= IIf(minutes >= 60, 2, 1) OrElse used + rvm > minutes Then Exit For
            AddItem(PI_REVIEW, rvm, used)
            gPlan.items(gPlan.n - 1).lessonId = L->id
            reviews += 1
        End If
    Next
    ' 3. puzzles from studied lessons
    Dim As Long nPuz = IIf(minutes >= 60, 10, IIf(minutes >= 30, 5, IIf(minutes >= 20, 4, 3)))
    If used + nPuz <= minutes + 2 Then
        Dim As PlanItem tmp
        If PickPuzzles(tmp, nPuz, focus) >= 2 Then
            AddItem(PI_PUZZLES, tmp.count, used)
            Dim As Long k = gPlan.n - 1
            For i As Long = 0 To tmp.count - 1: gPlan.items(k).stepLes(i) = tmp.stepLes(i): gPlan.items(k).stepNo(i) = tmp.stepNo(i): Next
            gPlan.items(k).count = tmp.count
            gPlan.items(k).extra = focus
        End If
    End If
    ' 4. the next lesson
    Dim As Long nextL = -1
    For li As Long = 0 To Course_LessonCount() - 1
        Dim As CourseLesson Ptr L = Course_Lesson(li)
        If L->moduleId = "PLACE" Then Continue For
        Dim As Long st = Prog_Get(L->id)->status
        If st <> LS_DONE AndAlso st <> LS_TESTEDOUT Then nextL = li: Exit For
    Next
    ' a lesson (or a segment of it) of about a third of the session
    Dim As Long lm = minutes * 3 \ 10
    If lm < 5 Then lm = 5
    If lm > 12 Then lm = 12
    If nextL >= 0 AndAlso used + 5 <= minutes + 1 Then
        If lm > minutes - used AndAlso minutes - used >= 5 Then lm = minutes - used
        AddItem(PI_LESSON, lm, used)
        gPlan.items(gPlan.n - 1).lessonId = Course_Lesson(nextL)->id
    End If
    ' 5. opening drill (rotating through openings with at least 5 half-moves)
    If minutes >= 20 AndAlso used + 2 <= minutes Then
        Dim As Long cand(0 To 199), nc = 0
        For i As Long = 0 To Tut_OpeningCount() - 1
            Dim As String mv = Tut_OpeningMoves(i)
            Dim As Long plies = 1
            For c As Long = 0 To Len(mv) - 1
                If mv[c] = 32 Then plies += 1
            Next
            If plies >= 5 AndAlso nc < 200 Then cand(nc) = i: nc += 1
        Next
        If nc > 0 Then
            AddItem(PI_DRILL, IIf(minutes >= 30, 3, 2), used)
            gPlan.items(gPlan.n - 1).opening = cand(today Mod nc)
        End If
    End If
    ' 5b. endgame practice: a play-out position from a studied endgame lesson (rotating daily)
    If minutes >= 30 AndAlso used + 4 <= minutes Then
        Dim As String eL(0 To 63)
        Dim As Long eS(0 To 63), ne = 0
        For li As Long = 0 To Course_LessonCount() - 1
            Dim As CourseLesson Ptr L = Course_Lesson(li)
            If L->topic <> "endgame" OrElse Not LessonStudied(li) Then Continue For
            For s As Long = 0 To L->stepCount - 1
                If Course_Step(li, s)->kind = STEP_PLAY AndAlso ne < 64 Then eL(ne) = L->id: eS(ne) = s: ne += 1
            Next
        Next
        If ne > 0 Then
            AddItem(PI_ENDGAME, 4, used)
            With gPlan.items(gPlan.n - 1)
                .stepLes(0) = eL(today Mod ne): .stepNo(0) = eS(today Mod ne): .count = 1
            End With
        End If
    End If
    ' 6. analyse the last game if it has not been analysed
    If minutes >= 20 AndAlso used + 3 <= minutes + 1 Then
        Dim As Long lastGame = -1, lastAna = -1
        For i As Long = 0 To Hist_Count() - 1
            If Hist_At(i)->kind = "game" Then lastGame = i
            If Hist_At(i)->kind = "analysis" Then lastAna = i
        Next
        If lastGame >= 0 AndAlso lastAna < lastGame AndAlso Hist_At(lastGame)->extra <> "" Then
            AddItem(PI_ANALYSE, IIf(minutes >= 30, 4, 3), used)
            gPlan.items(gPlan.n - 1).extra = Hist_At(lastGame)->extra
        End If
    End If
    ' 7. a training game
    ' a training game with the remaining time (at least 8 minutes)
    If minutes - used >= 8 Then
        Dim As Long gm = minutes - used
        If gm > 25 Then gm = 25
        AddItem(PI_GAME, gm, used)
    End If
    ' never empty: at least the next lesson or a game
    If gPlan.n = 0 Then
        If nextL >= 0 Then
            AddItem(PI_LESSON, minutes, used)
            gPlan.items(0).lessonId = Course_Lesson(nextL)->id
        Else
            AddItem(PI_GAME, minutes, used)
        End If
    End If
End Sub

Function Plan_Save() As Boolean
    If planPath = "" Then Return False
    Dim As String s = "chess-teacher-plan 1" & !"\n"
    s &= "day " & gPlan.day & " " & gPlan.minutes & " " & gPlan.restDay & " " & gPlan.postponed & !"\n"
    For i As Long = 0 To gPlan.n - 1
        With gPlan.items(i)
            s &= "item " & .kind & " " & .minutes & " " & .level & " " & .opening & " " & .count & " " & .done & " " & IIf(.lessonId = "", "-", .lessonId) & " " & IIf(.extra = "", "-", .extra)
            For k As Long = 0 To .count - 1
                If k < PLAN_MAXSTEPS AndAlso .stepLes(k) <> "" Then s &= " " & .stepLes(k) & ":" & .stepNo(k)
            Next
            s &= !"\n"
        End With
    Next
    Return Store_WriteChecked(planPath, s)
End Function

Function Plan_Load() As Boolean
    Dim As String c
    gPlan.n = 0: gPlan.day = 0
    If Store_ReadChecked(planPath, c) < 0 Then Return False
    If Left(c, 18) <> "chess-teacher-plan" Then Return False
    Dim As Long i = 1
    While i <= Len(c)
        Dim As Long j = InStr(i, c, !"\n")
        If j = 0 Then j = Len(c) + 1
        Dim As String ln = Mid(c, i, j - i) & " "
        i = j + 1
        Dim As String w(0 To 40)
        Dim As Long k = 0, a = 1
        While a <= Len(ln) AndAlso k <= 40
            Dim As Long b = InStr(a, ln, " ")
            If b > a Then w(k) = Mid(ln, a, b - a): k += 1
            a = b + 1
        Wend
        If w(0) = "day" AndAlso k >= 5 Then
            gPlan.day = ValInt(w(1)): gPlan.minutes = ValInt(w(2))
            gPlan.restDay = ValInt(w(3)): gPlan.postponed = ValInt(w(4))
        ElseIf w(0) = "item" AndAlso k >= 9 AndAlso gPlan.n < 16 Then
            Dim As PlanItem blank
            gPlan.items(gPlan.n) = blank
            With gPlan.items(gPlan.n)
                .kind = ValInt(w(1)): .minutes = ValInt(w(2)): .level = ValInt(w(3))
                .opening = ValInt(w(4)): .count = 0: .done = ValInt(w(6))
                .lessonId = IIf(w(7) = "-", "", w(7))
                .extra = IIf(w(8) = "-", "", w(8))
                For q As Long = 9 To k - 1
                    Dim As Long cp = InStr(w(q), ":")
                    If cp > 0 AndAlso .count < PLAN_MAXSTEPS Then
                        .stepLes(.count) = Left(w(q), cp - 1): .stepNo(.count) = ValInt(Mid(w(q), cp + 1))
                        .count += 1
                    End If
                Next
                If .kind <> PI_MISSED AndAlso .kind <> PI_PUZZLES AndAlso .kind <> PI_ENDGAME Then .count = ValInt(w(5))
            End With
            gPlan.n += 1
        End If
    Wend
    Return True
End Function
