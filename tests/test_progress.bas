' test_progress.bas - progress file: round trip, spaced review dates, damage recovery
#include once "../src/progress.bi"
#include once "../src/storage.bi"
#include once "testutil.bi"

Dim As String d = Test_TempDir("progress")
App_InitPaths(d)
Dim As String p = Path_Join(d, "progress.dat")
File_Delete(p): File_Delete(p & ".bak")
Prog_Init(p)
Prog_Reset()
CheckEq(Prog_DayText(Prog_Today() - Prog_Today()), "2000-01-01", "day 0 is 2000-01-01")
CheckEq(Prog_DayText(366), "2001-01-01", "leap year 2000 handled")
Prog_LessonStarted("A1", 3)
Check(Prog_Get("A1")->status = LS_STARTED AndAlso Prog_Get("A1")->stepAt = 3, "lesson started at step 3")
Prog_LessonFinished("A1", 60)
Check(Prog_Get("A1")->status = LS_STARTED, "60% is not a pass")
Check(Prog_Get("A1")->dueDay = Prog_Today() + 1, "weak result: review tomorrow")
Prog_LessonFinished("A1", 95)
Check(Prog_Get("A1")->status = LS_DONE AndAlso Prog_Get("A1")->best = 95, "passed with best 95")
Check(Prog_Get("A1")->dueDay = Prog_Today() + 14, "strong second result: review in two weeks")
Prog_TestedOut("B2")
Check(Prog_Get("B2")->status = LS_TESTEDOUT, "tested out")
Prog_Missed("A1", 4): Prog_Missed("A1", 4): Prog_Missed("B1", 2)
Check(Prog_MissedCount() = 2, "missed items without duplicates")
For i As Long = 1 To 4: Prog_Solved("B1", 2): Next
Check(Prog_MissedCount() = 1, "solved repeatedly: item retired")
Check(Prog_Save(), "save")
Dim As String ser = Prog_Serialize()
Prog_Reset()
Check(Prog_Load() = 0, "load")
CheckEq(Prog_Serialize(), ser, "round trip identical")
' damage: the backup copy is used
Check(Prog_Save(), "second save (creates .bak)")
Dim As String raw
File_ReadAll(p, raw)
File_WriteAll(p, Left(raw, Len(raw) \ 2))
Prog_Reset()
Check(Prog_Load() = 1 AndAlso Prog_Get("A1")->best = 95, "damaged file: progress recovered from backup")
File_Delete(p): File_Delete(p & ".bak")
Prog_Reset()
Check(Prog_Load() = -1 AndAlso Prog_MissedCount() = 0, "no file: empty progress")
End Test_Finish("test_progress")
