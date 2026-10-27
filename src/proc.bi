' proc.bi - child processes with redirected stdin/stdout (for UCI engines)
#pragma once

Type ProcHandle
#ifdef __FB_WIN32__
    hProcess As Any Ptr
    hIn As Any Ptr          ' our end: write to the child's stdin
    hOut As Any Ptr         ' our end: read the child's stdout
#else
    pid As Long
    fdIn As Long
    fdOut As Long
#endif
    running As Long
End Type

Declare Function Proc_Start(ByRef ph As ProcHandle, ByRef progPath As String, ByRef errMsg As String) As Boolean
Declare Function Proc_Write(ByRef ph As ProcHandle, ByRef s As String) As Boolean
' Blocking read; returns bytes read, 0 at end of file, -1 on error.
Declare Function Proc_Read(ByRef ph As ProcHandle, ByVal buf As UByte Ptr, ByVal maxLen As Long) As Long
Declare Function Proc_IsRunning(ByRef ph As ProcHandle) As Boolean
Declare Function Proc_WaitExit(ByRef ph As ProcHandle, ByVal ms As Long) As Boolean
Declare Sub Proc_Kill(ByRef ph As ProcHandle)
Declare Sub Proc_CloseWrite(ByRef ph As ProcHandle)
Declare Sub Proc_Close(ByRef ph As ProcHandle)
Declare Function Proc_IsExecutable(ByRef progPath As String) As Boolean
