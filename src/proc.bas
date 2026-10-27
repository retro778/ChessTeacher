' proc.bas - process spawning: Linux fork/execv + pipes, Windows CreateProcessW + pipes
#include once "proc.bi"
#include once "file.bi"

#ifdef __FB_WIN32__
#include once "windows.bi"

Private Function Utf8ToWide(ByRef s As String) As WString Ptr
    Dim As Long n = MultiByteToWideChar(CP_UTF8, 0, StrPtr(s), -1, 0, 0)
    If n <= 0 Then Return 0
    Dim As WString Ptr w = Callocate((n + 1) * SizeOf(WString))
    MultiByteToWideChar(CP_UTF8, 0, StrPtr(s), -1, w, n)
    Return w
End Function

Function Proc_IsExecutable(ByRef progPath As String) As Boolean
    Return FileExists(progPath)
End Function

Function Proc_Start(ByRef ph As ProcHandle, ByRef progPath As String, ByRef errMsg As String) As Boolean
    ph.running = 0
    ' no "program has stopped working" dialogs for crashing engines (inherited by the child)
    SetErrorMode(SEM_FAILCRITICALERRORS Or SEM_NOGPFAULTERRORBOX)
    Dim As String absPath = progPath
    If Mid(absPath, 2, 1) <> ":" AndAlso Left(absPath, 2) <> "\\" Then absPath = CurDir() & "\" & absPath
    If Not FileExists(absPath) Then errMsg = "file not found": Return False
    Dim As SECURITY_ATTRIBUTES sa
    sa.nLength = SizeOf(SECURITY_ATTRIBUTES)
    sa.bInheritHandle = TRUE
    Dim As HANDLE inR, inW, outR, outW
    If CreatePipe(@inR, @inW, @sa, 0) = 0 Then errMsg = "CreatePipe failed": Return False
    If CreatePipe(@outR, @outW, @sa, 0) = 0 Then
        CloseHandle(inR): CloseHandle(inW)
        errMsg = "CreatePipe failed": Return False
    End If
    ' our ends must not be inherited by the child
    SetHandleInformation(inW, HANDLE_FLAG_INHERIT, 0)
    SetHandleInformation(outR, HANDLE_FLAG_INHERIT, 0)
    Dim As STARTUPINFOW si
    si.cb = SizeOf(STARTUPINFOW)
    si.dwFlags = STARTF_USESTDHANDLES
    si.hStdInput = inR
    si.hStdOutput = outW
    si.hStdError = outW
    Dim As PROCESS_INFORMATION pi
    ' working directory = the engine's folder (some engines load files relative to it)
    Dim As String dirPart = absPath
    Dim As Long k = InStrRev(dirPart, Any "\/")
    If k > 0 Then dirPart = Left(dirPart, k - 1) Else dirPart = ""
    Dim As WString Ptr wcmd = Utf8ToWide("""" & absPath & """")
    Dim As WString Ptr wdir = IIf(dirPart <> "", Utf8ToWide(dirPart), 0)
    Dim As Long ok = CreateProcessW(0, wcmd, 0, 0, TRUE, CREATE_NO_WINDOW, 0, wdir, @si, @pi)
    Deallocate(wcmd)
    If wdir Then Deallocate(wdir)
    CloseHandle(inR): CloseHandle(outW)
    If ok = 0 Then
        CloseHandle(inW): CloseHandle(outR)
        errMsg = "CreateProcess failed (error " & GetLastError() & ")"
        Return False
    End If
    CloseHandle(pi.hThread)
    ph.hProcess = pi.hProcess
    ph.hIn = inW
    ph.hOut = outR
    ph.running = 1
    Return True
End Function

Function Proc_Write(ByRef ph As ProcHandle, ByRef s As String) As Boolean
    If ph.hIn = 0 Then Return False
    Dim As DWORD written
    If Len(s) = 0 Then Return True
    Return WriteFile(ph.hIn, StrPtr(s), Len(s), @written, 0) <> 0 AndAlso written = Len(s)
End Function

Function Proc_Read(ByRef ph As ProcHandle, ByVal buf As UByte Ptr, ByVal maxLen As Long) As Long
    If ph.hOut = 0 Then Return -1
    Dim As DWORD got
    If ReadFile(ph.hOut, buf, maxLen, @got, 0) = 0 Then
        If GetLastError() = ERROR_BROKEN_PIPE Then Return 0
        Return -1
    End If
    Return got
End Function

Function Proc_IsRunning(ByRef ph As ProcHandle) As Boolean
    If ph.hProcess = 0 Then Return False
    Dim As DWORD code
    If GetExitCodeProcess(ph.hProcess, @code) = 0 Then Return False
    Return code = STILL_ACTIVE
End Function

Function Proc_WaitExit(ByRef ph As ProcHandle, ByVal ms As Long) As Boolean
    If ph.hProcess = 0 Then Return True
    Return WaitForSingleObject(ph.hProcess, ms) = WAIT_OBJECT_0
End Function

Sub Proc_Kill(ByRef ph As ProcHandle)
    If ph.hProcess Then TerminateProcess(ph.hProcess, 1)
End Sub

Sub Proc_CloseWrite(ByRef ph As ProcHandle)
    If ph.hIn Then CloseHandle(ph.hIn): ph.hIn = 0
End Sub

Sub Proc_Close(ByRef ph As ProcHandle)
    Proc_CloseWrite(ph)
    If ph.hOut Then CloseHandle(ph.hOut): ph.hOut = 0
    If ph.hProcess Then CloseHandle(ph.hProcess): ph.hProcess = 0
    ph.running = 0
End Sub

#else
' ---------------- POSIX ----------------
Extern "C"
Declare Function c_pipe Alias "pipe"(ByVal fds As Long Ptr) As Long
Declare Function c_fork Alias "fork"() As Long
Declare Function c_dup2 Alias "dup2"(ByVal a As Long, ByVal b As Long) As Long
Declare Function c_execv Alias "execv"(ByVal path As ZString Ptr, ByVal argv As ZString Ptr Ptr) As Long
Declare Function c_close Alias "close"(ByVal fd As Long) As Long
Declare Function c_read Alias "read"(ByVal fd As Long, ByVal buf As Any Ptr, ByVal n As UInteger) As Integer
Declare Function c_write Alias "write"(ByVal fd As Long, ByVal buf As Any Ptr, ByVal n As UInteger) As Integer
Declare Function c_waitpid Alias "waitpid"(ByVal pid As Long, ByVal status As Long Ptr, ByVal opts As Long) As Long
Declare Function c_kill Alias "kill"(ByVal pid As Long, ByVal sig As Long) As Long
Declare Sub c_exit Alias "_exit"(ByVal code As Long)
Declare Function c_access Alias "access"(ByVal path As ZString Ptr, ByVal mode As Long) As Long
Declare Function c_chdir Alias "chdir"(ByVal path As ZString Ptr) As Long
Declare Function c_signal Alias "signal"(ByVal sig As Long, ByVal handler As Any Ptr) As Any Ptr
Declare Function c_fcntl Alias "fcntl"(ByVal fd As Long, ByVal cmd As Long, ByVal arg As Long) As Long
Declare Function c_usleep Alias "usleep"(ByVal usec As ULong) As Long
End Extern

Const SIGPIPE_ = 13
Const SIGKILL_ = 9
Const WNOHANG_ = 1
Const F_SETFD_ = 2
Const FD_CLOEXEC_ = 1
Const X_OK_ = 1

Function Proc_IsExecutable(ByRef progPath As String) As Boolean
    If progPath = "" Then Return False
    Return c_access(StrPtr(progPath), X_OK_) = 0 AndAlso FileExists(progPath)
End Function

Function Proc_Start(ByRef ph As ProcHandle, ByRef progPath As String, ByRef errMsg As String) As Boolean
    ph.running = 0: ph.pid = 0: ph.fdIn = -1: ph.fdOut = -1
    ' absolute path: the child changes into the engine's folder before exec
    Dim As String absPath = progPath
    If Left(absPath, 1) <> "/" Then absPath = CurDir() & "/" & absPath
    If Not FileExists(absPath) Then errMsg = "file not found": Return False
    If c_access(StrPtr(absPath), X_OK_) <> 0 Then errMsg = "file is not executable": Return False
    ' a write to a crashed engine must not terminate this program
    c_signal(SIGPIPE_, CPtr(Any Ptr, 1))   ' SIG_IGN
    Dim As Long pin(0 To 1), pout(0 To 1)
    If c_pipe(@pin(0)) <> 0 Then errMsg = "pipe failed": Return False
    If c_pipe(@pout(0)) <> 0 Then c_close(pin(0)): c_close(pin(1)): errMsg = "pipe failed": Return False
    ' everything the child needs is prepared before fork()
    Dim As ZString Ptr argv(0 To 1)
    Dim As String p0 = absPath
    argv(0) = StrPtr(p0): argv(1) = 0
    Dim As String dirPart = absPath
    Dim As Long k = InStrRev(dirPart, "/")
    If k > 1 Then dirPart = Left(dirPart, k - 1) Else dirPart = "."
    Dim As Long pid = c_fork()
    If pid < 0 Then
        c_close(pin(0)): c_close(pin(1)): c_close(pout(0)): c_close(pout(1))
        errMsg = "fork failed": Return False
    End If
    If pid = 0 Then
        ' child
        c_dup2(pin(0), 0)
        c_dup2(pout(1), 1)
        c_dup2(pout(1), 2)
        For fd As Long = 3 To 255
            c_close(fd)
        Next
        c_chdir(StrPtr(dirPart))
        c_execv(StrPtr(p0), @argv(0))
        c_exit(127)
    End If
    c_close(pin(0)): c_close(pout(1))
    c_fcntl(pin(1), F_SETFD_, FD_CLOEXEC_)
    c_fcntl(pout(0), F_SETFD_, FD_CLOEXEC_)
    ph.pid = pid
    ph.fdIn = pin(1)
    ph.fdOut = pout(0)
    ph.running = 1
    Return True
End Function

Function Proc_Write(ByRef ph As ProcHandle, ByRef s As String) As Boolean
    If ph.fdIn < 0 Then Return False
    Dim As Long done = 0, n = Len(s)
    While done < n
        Dim As Integer w = c_write(ph.fdIn, StrPtr(s) + done, n - done)
        If w <= 0 Then Return False
        done += w
    Wend
    Return True
End Function

Function Proc_Read(ByRef ph As ProcHandle, ByVal buf As UByte Ptr, ByVal maxLen As Long) As Long
    If ph.fdOut < 0 Then Return -1
    Dim As Integer r = c_read(ph.fdOut, buf, maxLen)
    If r < 0 Then Return -1
    Return r
End Function

Function Proc_IsRunning(ByRef ph As ProcHandle) As Boolean
    If ph.pid <= 0 Then Return False
    If ph.running = 0 Then Return False
    Dim As Long st
    Dim As Long r = c_waitpid(ph.pid, @st, WNOHANG_)
    If r = ph.pid OrElse r < 0 Then ph.running = 0: Return False
    Return True
End Function

Function Proc_WaitExit(ByRef ph As ProcHandle, ByVal ms As Long) As Boolean
    Dim As Long waited = 0
    While waited <= ms
        If Not Proc_IsRunning(ph) Then Return True
        c_usleep(10000)
        waited += 10
    Wend
    Return Not Proc_IsRunning(ph)
End Function

Sub Proc_Kill(ByRef ph As ProcHandle)
    If ph.pid > 0 AndAlso ph.running Then
        c_kill(ph.pid, SIGKILL_)
        Proc_WaitExit(ph, 500)
    End If
End Sub

Sub Proc_CloseWrite(ByRef ph As ProcHandle)
    If ph.fdIn >= 0 Then c_close(ph.fdIn): ph.fdIn = -1
End Sub

Sub Proc_Close(ByRef ph As ProcHandle)
    Proc_CloseWrite(ph)
    If ph.fdOut >= 0 Then c_close(ph.fdOut): ph.fdOut = -1
    If ph.pid > 0 AndAlso ph.running Then Proc_WaitExit(ph, 200)
    ph.running = 0
End Sub
#endif
