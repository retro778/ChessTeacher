' test_backup.bas - backup, damaged backups, path safety and restore
#include once "../src/backup.bi"
#include once "../src/storage.bi"
#include once "testutil.bi"

Dim As String d = Test_TempDir("backup")
App_InitPaths(d)
Dim As String dd = App_DataDir()
' clean start
Dim As String old()
For k As Long = 0 To Dir_List(Backup_Dir(), "*.ctbackup", old()) - 1: File_Delete(Path_Join(Backup_Dir(), old(k))): Next
Check(Store_WriteChecked(Path_Join(dd, "progress.dat"), "lesson A1 3 90" & !"\n"), "write progress")
Check(Store_WriteChecked(Path_Join(dd, "history.dat"), "chess-teacher-history 1" & !"\n" & "100|lesson|A1|90|" & !"\n"), "write history")
Check(File_WriteAll(Path_Join(dd, "settings.ini"), "language=he" & !"\n"), "write settings")
Check(Store_WriteAtomic(Path_Join(Path_Join(dd, "games"), "g1.pgn"), "[Event ""x""]" & !"\n\n" & "1.e4 *" & !"\n"), "write game")
' binary-safe content (newlines, the word "file", NUL)
Check(Store_WriteAtomic(Path_Join(Path_Join(dd, "saves"), "s1.pgn"), "a" & !"\n" & "file x 3" & !"\n" & Chr(0) & "z"), "write save")
Dir_Make(Path_Join(dd, "tournaments"))
Check(Store_WriteChecked(Path_Join(Path_Join(dd, "tournaments"), "t1.dat"), "chess-teacher-tournament 1" & !"\n"), "write tournament")
Dim As String em
Dim As String bk = Path_Join(Backup_Dir(), Backup_NewName("backup"))
Dim As Long n = Backup_Create(bk, em)
Check(n = 6, "backup holds 6 files incl. a tournament (" & n & " " & em & ")")
Check(Backup_Check(bk, em) = 6, "backup checks out")
Dim As String nm()
Check(Backup_List(nm()) = 1, "backup listed")

' change the data, then restore
Store_WriteChecked(Path_Join(dd, "progress.dat"), "lesson A1 3 10" & !"\n")
File_Delete(Path_Join(Path_Join(dd, "saves"), "s1.pgn"))
Check(Backup_Restore(bk, em) = 6, "restore " & em)
Dim As String c
Check(Store_ReadChecked(Path_Join(dd, "progress.dat"), c) = 0 AndAlso c = "lesson A1 3 90" & !"\n", "progress restored")
Check(File_ReadAll(Path_Join(Path_Join(dd, "saves"), "s1.pgn"), c) AndAlso c = "a" & !"\n" & "file x 3" & !"\n" & Chr(0) & "z", "binary-safe save restored")
Check(Backup_List(nm()) = 2, "safety backup made before restoring")

' a damaged backup is refused and changes nothing
Dim As String raw
File_ReadAll(bk, raw)
Dim As String bad = Path_Join(Backup_Dir(), "damaged.ctbackup")
Dim As String r2 = raw
Mid(r2, Len(r2) \ 2, 1) = IIf(Mid(r2, Len(r2) \ 2, 1) = "x", "y", "x")
File_WriteAll(bad, r2)
Store_WriteChecked(Path_Join(dd, "progress.dat"), "lesson A1 3 55" & !"\n")
Check(Backup_Restore(bad, em) < 0, "damaged backup refused (" & em & ")")
Check(Store_ReadChecked(Path_Join(dd, "progress.dat"), c) = 0 AndAlso InStr(c, " 55") > 0, "data unchanged after refused restore")
' a backup that tries to write outside the data folder is refused
Dim As String evil = Path_Join(Backup_Dir(), "evil.ctbackup")
Store_WriteChecked(evil, "chess-teacher-backup 1" & !"\n" & "file games/../../x.pgn 1" & !"\n" & "x" & !"\n" & "end 1" & !"\n")
Check(Backup_Restore(evil, em) < 0 AndAlso Left(em, 4) = "name", "path escape refused")
Store_WriteChecked(evil, "chess-teacher-backup 1" & !"\n" & "file ../settings.ini 1" & !"\n" & "x" & !"\n" & "end 1" & !"\n")
Check(Backup_Check(evil, em) < 0, "unknown file name refused")
' truncated content
Store_WriteChecked(evil, "chess-teacher-backup 1" & !"\n" & "file plan.dat 99" & !"\n" & "x" & !"\n" & "end 1" & !"\n")
Check(Backup_Check(evil, em) < 0, "truncated backup refused")
Store_WriteChecked(evil, "chess-teacher-backup 1" & !"\n" & "file tournaments/x.pgn 1" & !"\n" & "x" & !"\n" & "end 1" & !"\n")
Check(Backup_Check(evil, em) < 0, "only .dat files in the tournaments folder")
File_Delete(evil): File_Delete(bad)
End Test_Finish("test_backup")
