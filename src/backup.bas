' backup.bas - backup and restore
#include once "backup.bi"
#include once "storage.bi"

Const BK_MAGIC = "chess-teacher-backup 1"

Function Backup_Dir() As String
    Return Path_Join(App_DataDir(), "backups")
End Function

Function Backup_NewName(ByRef prefix As String) As String
    Dim As String d = Date, t = Time
    Return prefix & "_" & Mid(d, 7, 4) & Left(d, 2) & Mid(d, 4, 2) & "_" & Left(t, 2) & Mid(t, 4, 2) & Right(t, 2) & ".ctbackup"
End Function

' files that belong to the learner, relative to the data directory
Private Function CollectFiles(rel() As String) As Long
    Dim As Long n = 0
    ReDim rel(0 To 15)
    Dim As String singles(0 To 3) = {"settings.ini", "progress.dat", "history.dat", "plan.dat"}
    For i As Long = 0 To 3
        If File_Exists(Path_Join(App_DataDir(), singles(i))) Then rel(n) = singles(i): n += 1
    Next
    Dim As String dirs(0 To 2) = {"games", "saves", "tournaments"}
    For d As Long = 0 To 2
        Dim As String nm()
        Dim As Long c = Dir_List(Path_Join(App_DataDir(), dirs(d)), IIf(d = 2, "*.dat", "*.pgn"), nm())
        For k As Long = 0 To c - 1
            If n > UBound(rel) Then ReDim Preserve rel(0 To n + 64)
            rel(n) = dirs(d) & "/" & nm(k): n += 1
        Next
    Next
    Return n
End Function

Private Function RelToPath(ByRef rel As String) As String
    Dim As Long sl = InStr(rel, "/")
    If sl = 0 Then Return Path_Join(App_DataDir(), rel)
    Return Path_Join(Path_Join(App_DataDir(), Left(rel, sl - 1)), Mid(rel, sl + 1))
End Function

' only known names: no path tricks from a modified backup file
Private Function SafeRel(ByRef rel As String) As Boolean
    If rel = "settings.ini" OrElse rel = "progress.dat" OrElse rel = "history.dat" OrElse rel = "plan.dat" Then Return True
    Dim As String d
    If Left(rel, 6) = "games/" Then
        d = Mid(rel, 7)
    ElseIf Left(rel, 6) = "saves/" Then
        d = Mid(rel, 7)
    ElseIf Left(rel, 12) = "tournaments/" Then
        d = Mid(rel, 13)
        If LCase(Right(d, 4)) <> ".dat" Then Return False
    Else
        Return False
    End If
    If d = "" OrElse (LCase(Right(d, 4)) <> ".pgn" AndAlso Left(rel, 12) <> "tournaments/") OrElse Len(d) > 120 Then Return False
    For i As Long = 0 To Len(d) - 1
        Dim As Long c = d[i]
        If c = Asc("/") OrElse c = Asc("\") OrElse c = Asc(":") OrElse c < 32 Then Return False
    Next
    If InStr(d, "..") > 0 Then Return False
    Return True
End Function

' Returns the number of files written into the backup, -1 on failure.
Function Backup_Create(ByRef destPath As String, ByRef errMsg As String) As Long
    Dim As String rel()
    Dim As Long n = CollectFiles(rel())
    Dim As String s = BK_MAGIC & !"\n"
    Dim As Long cnt = 0
    For i As Long = 0 To n - 1
        Dim As String c
        If File_ReadAll(RelToPath(rel(i)), c) Then
            s &= "file " & rel(i) & " " & Len(c) & !"\n" & c & !"\n"
            cnt += 1
        End If
    Next
    s &= "end " & cnt & !"\n"
    If Not Store_WriteChecked(destPath, s) Then errMsg = "write": Return -1
    ' verify what was written
    Dim As String back
    If Store_ReadChecked(destPath, back) <> 0 OrElse back <> s Then errMsg = "verify": Return -1
    Return cnt
End Function

Private Function ParseBackup(ByRef s As String, rel() As String, content() As String, ByRef errMsg As String) As Long
    If Left(s, Len(BK_MAGIC)) <> BK_MAGIC Then errMsg = "format": Return -1
    Dim As Long i = Len(BK_MAGIC) + 2, n = 0
    ReDim rel(0 To 15): ReDim content(0 To 15)
    Do
        If i > Len(s) Then errMsg = "truncated": Return -1
        Dim As Long j = InStr(i, s, !"\n")
        If j = 0 Then errMsg = "truncated": Return -1
        Dim As String hdr = Mid(s, i, j - i)
        i = j + 1
        If Left(hdr, 4) = "end " Then
            If ValInt(Mid(hdr, 5)) <> n Then errMsg = "count": Return -1
            Exit Do
        End If
        If Left(hdr, 5) <> "file " Then errMsg = "format": Return -1
        Dim As Long sp = InStrRev(hdr, " ")
        Dim As String nm = Mid(hdr, 6, sp - 6)
        Dim As Long ln = ValInt(Mid(hdr, sp + 1))
        If Not SafeRel(nm) Then errMsg = "name " & nm: Return -1
        If ln < 0 OrElse i + ln > Len(s) + 1 Then errMsg = "truncated": Return -1
        If n > UBound(rel) Then ReDim Preserve rel(0 To n + 64): ReDim Preserve content(0 To n + 64)
        rel(n) = nm
        content(n) = Mid(s, i, ln)
        n += 1
        i += ln + 1
    Loop
    Return n
End Function

' Checks a backup without changing anything. Returns its number of files, -1 if unusable.
Function Backup_Check(ByRef srcPath As String, ByRef errMsg As String) As Long
    Dim As String s
    If Store_ReadChecked(srcPath, s) <> 0 Then errMsg = "checksum": Return -1
    Dim As String rel(), content()
    Return ParseBackup(s, rel(), content(), errMsg)
End Function

' Restores a backup. The current data is backed up first (backups/before_restore_*.ctbackup).
' Files that are not in the backup are left as they are. Returns the files restored, -1 on error.
Function Backup_Restore(ByRef srcPath As String, ByRef errMsg As String) As Long
    Dim As String s
    ' a damaged backup is refused (no fallback to the .bak of a backup file)
    If Store_ReadChecked(srcPath, s) <> 0 Then errMsg = "checksum": Return -1
    Dim As String rel(), content()
    Dim As Long n = ParseBackup(s, rel(), content(), errMsg)
    If n < 0 Then Return -1
    Dim As String e2
    If Backup_Create(Path_Join(Backup_Dir(), Backup_NewName("before_restore")), e2) < 0 Then errMsg = "safety backup " & e2: Return -1
    Dim As Long ok = 0
    For k As Long = 0 To n - 1
        If Store_WriteAtomic(RelToPath(rel(k)), content(k)) Then ok += 1 Else errMsg = "write " & rel(k)
    Next
    If ok < n Then Return -1
    Return ok
End Function

' backups in the backups folder, newest first
Function Backup_List(names() As String) As Long
    Dim As Long n = Dir_List(Backup_Dir(), "*.ctbackup", names())
    For a As Long = 1 To n - 1
        Dim As Long b = a
        While b > 0 AndAlso Right(names(b - 1), 24) < Right(names(b), 24)
            Swap names(b - 1), names(b)
            b -= 1
        Wend
    Next
    Return n
End Function
