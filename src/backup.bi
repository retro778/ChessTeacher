' backup.bi - backup, export and restore of the learner's data (GUI-free).
' A backup is one checksummed text file (*.ctbackup) holding settings, progress, history,
' the daily plan, archived games and saved games. Restoring first backs up the current data.
#pragma once

Declare Function Backup_Create(ByRef destPath As String, ByRef errMsg As String) As Long
Declare Function Backup_Restore(ByRef srcPath As String, ByRef errMsg As String) As Long
Declare Function Backup_Check(ByRef srcPath As String, ByRef errMsg As String) As Long
Declare Function Backup_List(names() As String) As Long
Declare Function Backup_Dir() As String
Declare Function Backup_NewName(ByRef prefix As String) As String
