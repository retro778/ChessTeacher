' storage.bi - paths, directories, safe (atomic, checksummed) file saving, logging
#pragma once

Declare Function Path_Join(ByRef a As String, ByRef b As String) As String
Declare Function File_Exists(ByRef p As String) As Boolean
Declare Function Dir_Exists(ByRef p As String) As Boolean
Declare Function Dir_Make(ByRef p As String) As Boolean
Declare Function File_ReadAll(ByRef p As String, ByRef content As String) As Boolean
Declare Function File_WriteAll(ByRef p As String, ByRef content As String) As Boolean
Declare Function File_Delete(ByRef p As String) As Boolean
Declare Function File_Copy(ByRef src As String, ByRef dst As String) As Boolean
Declare Function Dir_List(ByRef dirPath As String, ByRef pattern As String, names() As String) As Long
Declare Function Crc32_Of(ByRef s As String) As ULong

' Atomic replace: writes <p>.tmp, verifies it, keeps the previous file as <p>.bak.
Declare Function Store_WriteAtomic(ByRef p As String, ByRef content As String) As Boolean
' Checked files carry a first line "#CTSUM <crc32> <length>". Reading falls back to <p>.bak.
' Returns 0 = ok, 1 = primary damaged/missing but backup restored, -1 = nothing usable.
Declare Function Store_WriteChecked(ByRef p As String, ByRef content As String) As Boolean
Declare Function Store_ReadChecked(ByRef p As String, ByRef content As String) As Long

Declare Sub App_InitPaths(ByRef overrideDataDir As String)
Declare Function App_ResDir() As String
Declare Function App_DataDir() As String
Declare Sub Log_Msg(ByRef msg As String)
