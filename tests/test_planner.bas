' test_planner.bas - history, weaknesses, adaptive level and the daily plan
#include once "../src/planner.bi"
#include once "../src/history.bi"
#include once "../src/progress.bi"
#include once "../src/course.bi"
#include once "../src/tutor.bi"
#include once "../src/storage.bi"
#include once "testutil.bi"

Ch_Init()
Dim As String d = Test_TempDir("planner")
App_InitPaths(d)
Dim As String root = ExePath() & "/.."
Dim As String em
Check(Course_Load(root & "/data/course", em), "course loads")
Tut_LoadOpenings(root & "/data/openings/plans.txt")
Prog_Init(Path_Join(d, "progress.dat")): Prog_Reset()
Hist_Init(Path_Join(d, "history.dat")): Hist_Reset()
Plan_Init(Path_Join(d, "plan.dat"))

' a new learner: the plan starts with the first lesson
Plan_Build(20)
Check(gPlan.n >= 1, "plan has items")
Dim As Long hasLesson = 0
For i As Long = 0 To gPlan.n - 1
    If gPlan.items(i).kind = PI_LESSON AndAlso gPlan.items(i).lessonId = "A1" Then hasLesson = 1
    Check(gPlan.items(i).kind <> PI_PUZZLES, "no puzzles before any lesson was studied")
Next
Check(hasLesson, "new learner: lesson A1 recommended")

' after some lessons, mistakes and a game
For Each1 As Long = 0 To 3
Next
Prog_LessonFinished("A1", 90): Prog_LessonFinished("A2", 95): Prog_LessonFinished("A14", 80)
Prog_LessonFinished("B2", 60)
Prog_Get("A1")->dueDay = Prog_Today() - 1          ' review due
Prog_Missed("A2", 3)
Prog_MissedAt(0)->day = Prog_Today() - 2             ' due (box 1, 1 day)
Prog_Missed("A14", 2)                                 ' just missed today: not due yet
Hist_Add("mistake", "hanging", ""): Hist_Add("mistake", "hanging", ""): Hist_Add("mistake", "fork", "")
Hist_Add("game", "engine 3 white", "win", "g1.pgn")
Dim As String cats()
Dim As Long cnt()
Check(Hist_Weaknesses(cats(), cnt(), 0) = 2 AndAlso cats(0) = "hanging" AndAlso cnt(0) = 2, "weaknesses counted and sorted")
CheckEq(Plan_Focus(), "hanging", "focus on undefended pieces")
Dim As String ml()
Dim As Long ms()
Check(Plan_MissedDue(ml(), ms(), 10) = 1 AndAlso ml(0) = "A2", "only the due missed exercise")

For Each2 As Long = 0 To 3
    Dim As Long mins(0 To 3) = {10, 20, 30, 60}
    Plan_Build(mins(Each2))
    Dim As Long total = 0, kinds = 0, puz = -1
    For i As Long = 0 To gPlan.n - 1
        total += gPlan.items(i).minutes
        If gPlan.items(i).kind = PI_PUZZLES Then puz = i
    Next
    Check(total <= mins(Each2) + 5, mins(Each2) & " min plan fits (" & total & " min, " & gPlan.n & " items)")
    If mins(Each2) >= 20 Then
        Dim As Long hasMiss = 0, hasRev = 0, hasDrill = 0, hasAna = 0
        For i As Long = 0 To gPlan.n - 1
            Select Case gPlan.items(i).kind
            Case PI_MISSED: hasMiss = 1
            Case PI_REVIEW: If gPlan.items(i).lessonId = "A1" Then hasRev = 1
            Case PI_DRILL: hasDrill = IIf(gPlan.items(i).opening >= 0, 1, 0)
            Case PI_ANALYSE: hasAna = 1
            End Select
        Next
        Check(hasMiss AndAlso hasRev, mins(Each2) & " min: missed exercise and due review included")
        If mins(Each2) >= 30 Then
            Check(hasDrill, mins(Each2) & " min: opening drill included")
            Check(hasAna, mins(Each2) & " min: last game analysis suggested")
        Else
            Check(hasDrill OrElse hasAna, "20 min: opening drill or game analysis included")
        End If
        Check(puz >= 0, mins(Each2) & " min: puzzles included")
        If puz >= 0 Then
            ' puzzles from B2 (which teaches "hanging") come first
            CheckEq(gPlan.items(puz).stepLes(0), "B2", "puzzles focus on the weakness")
            Dim As Long okAll = 1
            For k As Long = 0 To gPlan.items(puz).count - 1
                Dim As Long li = Course_FindLesson(gPlan.items(puz).stepLes(k))
                If li < 0 OrElse Course_Step(li, gPlan.items(puz).stepNo(k))->kind <> STEP_MOVE Then okAll = 0
            Next
            Check(okAll, "puzzles are move exercises of studied lessons")
        End If
    End If
Next

' endgame practice appears once an endgame lesson was studied
Prog_LessonFinished("F1", 80)
Plan_Build(30)
Dim As Long eg = -1, tot30 = 0
For i As Long = 0 To gPlan.n - 1
    tot30 += gPlan.items(i).minutes
    If gPlan.items(i).kind = PI_ENDGAME Then eg = i
Next
Check(eg >= 0, "30 min plan with endgame practice")
If eg >= 0 Then
    Dim As Long eli = Course_FindLesson(gPlan.items(eg).stepLes(0))
    Check(eli >= 0 AndAlso Course_Step(eli, gPlan.items(eg).stepNo(0))->kind = STEP_PLAY, "endgame item is a play-out step")
End If
Check(tot30 <= 35, "30 min plan still fits (" & tot30 & ")")
' save / load
gPlan.items(0).done = 1
Check(Plan_Save(), "plan saved")
Dim As Long n0 = gPlan.n, c0 = gPlan.items(0).count
Dim As String l0 = gPlan.items(0).stepLes(0)
gPlan.n = 0
Check(Plan_Load() AndAlso gPlan.n = n0 AndAlso gPlan.items(0).done = 1 AndAlso gPlan.items(0).count = c0 AndAlso gPlan.items(0).stepLes(0) = l0, "plan round trip")
Check(Plan_IsCurrent(), "plan is today's")

' adaptive level
Hist_Reset()
Hist_Add("game", "engine 4 white", "win", "")
Hist_Add("game", "engine 4 black", "win", "")
Check(Hist_SuggestedLevel(4) = 5, "two wins: next level")
Hist_Add("game", "engine 5 white", "loss", ""): Hist_Add("game", "engine 5 black", "loss", "")
Check(Hist_SuggestedLevel(5) = 4, "two losses: previous level")
Dim As Long w, dr, l
Hist_GameStats(0, w, dr, l)
Check(w = 2 AndAlso l = 2, "game statistics")
Check(Hist_ActiveDays(0) = 1, "one active day")
' history file round trip and damage recovery
Check(Hist_Save(), "history saved")
Dim As String ser = Hist_Serialize()
Hist_Reset()
Check(Hist_Load() = 0 AndAlso Hist_Serialize() = ser, "history round trip")
End Test_Finish("test_planner")
