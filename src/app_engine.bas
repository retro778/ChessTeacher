' app_engine.bas - which engine the program uses, starting it on demand, and the
' automatic fallback to the built-in engine (included by chessteacher.bas)

Const EKIND_NONE = 0
Const EKIND_BUILTIN = 1
Const EKIND_EXTERNAL = 2

Dim Shared As UciEngine gEng
Dim Shared As Long gEngKind
Dim Shared As String gEngNotice      ' translated message about the last engine problem
Dim Shared As Long gExtSkip           ' automatic mode: detected engines skipped after failing (e.g. CPU too old)

' Faster builds first (a build needing newer CPU instructions fails at start on older
' processors; the next one is then tried).
Private Function BuildRank(ByRef p As String) As Long
    Dim As String n = LCase(p)
    If InStr(n, "avx2") OrElse InStr(n, "bmi2") Then Return 3
    If InStr(n, "sse41") OrElse InStr(n, "popcnt") Then Return 2
    If InStr(n, "sse2") OrElse InStr(n, "sse3") Then Return 1
    Return 0
End Function

Function EngMgr_BuiltinPath() As String
#ifdef __FB_WIN32__
    Return Path_Join(Path_Join(App_ResDir(), "engines"), "ctengine.exe")
#else
    Return Path_Join(Path_Join(App_ResDir(), "engines"), "ctengine")
#endif
End Function

' Engines found automatically (bundled folder and usual system places).
Function EngMgr_FindEngines(found() As String) As Long
    Dim As Long n = 0
    ReDim found(0 To 15)
    Dim As String cands(Any)
    Dim As Long nc = 0
    Dim As String ed = Path_Join(App_ResDir(), "engines")
#ifdef __FB_WIN32__
    Dim As String sub1 = Path_Join(ed, "win32")
    Dim As String dirs(0 To 1) = {ed, sub1}
    For d As Long = 0 To 1
        Dim As String nm()
        Dim As Long k = Dir_List(dirs(d), "*.exe", nm())
        For i As Long = 0 To k - 1
            If LCase(nm(i)) <> "ctengine.exe" Then
                ReDim Preserve cands(0 To nc): cands(nc) = Path_Join(dirs(d), nm(i)): nc += 1
            End If
        Next
    Next
#else
    Dim As String fixed(0 To 5) = {Path_Join(Path_Join(ed, "linux64"), "stockfish"), Path_Join(ed, "stockfish"), _
        "/usr/games/stockfish", "/usr/bin/stockfish", "/usr/local/bin/stockfish", Environ("HOME") & "/.local/bin/stockfish"}
    For i As Long = 0 To 5
        ReDim Preserve cands(0 To nc): cands(nc) = fixed(i): nc += 1
    Next
#endif
    ' stable sort: highest build rank first
    For i As Long = 1 To nc - 1
        Dim As Long j = i
        While j > 0 AndAlso BuildRank(cands(j - 1)) < BuildRank(cands(j))
            Swap cands(j - 1), cands(j)
            j -= 1
        Wend
    Next
    For i As Long = 0 To nc - 1
        If Proc_IsExecutable(cands(i)) Then
            Dim As Long dup = 0
            For j As Long = 0 To n - 1
                If found(j) = cands(i) Then dup = 1
            Next
            If dup = 0 AndAlso n <= UBound(found) Then found(n) = cands(i): n += 1
        End If
    Next
    Return n
End Function

' The external engine that "automatic" would use: the configured path, else the first one found.
Function EngMgr_ExternalPath() As String
    If gSet.enginePath <> "" AndAlso Proc_IsExecutable(gSet.enginePath) Then Return gSet.enginePath
    If gSet.engineMode = 2 Then Return gSet.enginePath
    Dim As String f()
    Dim As Long n = EngMgr_FindEngines(f())
    If gExtSkip < n Then Return f(gExtSkip)
    Return ""
End Function

Private Function EngMgr_StartKind(ByVal kind As Long) As Boolean
    Eng_Quit(gEng)
    Dim As String p = IIf(kind = EKIND_BUILTIN, EngMgr_BuiltinPath(), EngMgr_ExternalPath())
    gEngKind = kind
    If Not Eng_Start(gEng, p) Then
        Log_Msg("engine start failed: " & gEng.errKey & " " & gEng.errDetail & " (" & p & ")")
        Return False
    End If
    ' options are queued until the handshake ends; engines ignore unknown names
    Eng_SetOption(gEng, "Threads", Str(gSet.engineThreads))
    Eng_SetOption(gEng, "Hash", Str(IIf(kind = EKIND_BUILTIN, IIf(gSet.engineHashMB > 256, 256, gSet.engineHashMB), gSet.engineHashMB)))
    Return True
End Function

' Makes sure an engine process is running or starting. Returns False if none can be started.
Function EngMgr_Ensure() As Boolean
    If gEng.state = ENG_READY OrElse gEng.state = ENG_THINKING OrElse gEng.state = ENG_STARTING Then Return True
    Dim As Long want = EKIND_BUILTIN
    Select Case gSet.engineMode
    Case 1: want = EKIND_BUILTIN
    Case 2: want = EKIND_EXTERNAL
    Case Else
        want = IIf(EngMgr_ExternalPath() <> "", EKIND_EXTERNAL, EKIND_BUILTIN)
    End Select
    ' after an external engine failed once in automatic mode, keep using the built-in one
    If gEng.state = ENG_FAILED AndAlso gEngKind = EKIND_EXTERNAL AndAlso gSet.engineMode <> 2 Then want = EKIND_BUILTIN
    If EngMgr_StartKind(want) Then Return True
    If want = EKIND_EXTERNAL Then
        gEngNotice = TrF("eng.fallback", Tr(gEng.errKey))
        Return EngMgr_StartKind(EKIND_BUILTIN)
    End If
    Return False
End Function

' Called every frame: processes engine output; switches to the built-in engine when an
' external engine fails (a game must never get stuck because of the engine).
Sub EngMgr_Poll(ByVal now As Double)
    If gEng.state = ENG_OFF Then Exit Sub
    Dim As Long before = gEng.state
    Eng_Poll(gEng, now)
    If gEng.state = ENG_FAILED AndAlso before <> ENG_FAILED Then
        Log_Msg("engine failed: " & gEng.errKey & " " & gEng.errDetail)
        If gEngKind = EKIND_EXTERNAL Then
            gEngNotice = TrF("eng.fallback", Tr(gEng.errKey))
            ' automatic mode with detected engines: try the next detected build first
            Dim As String f()
            Dim As Long n = EngMgr_FindEngines(f())
            If CBool(gSet.engineMode = 0) AndAlso (CBool(gSet.enginePath = "") OrElse Not Proc_IsExecutable(gSet.enginePath)) AndAlso CBool(gExtSkip + 1 < n) Then
                gExtSkip += 1
                Log_Msg("trying the next detected engine: " & f(gExtSkip))
                EngMgr_StartKind(EKIND_EXTERNAL)
            Else
                Ui_Toast(gEngNotice, TOAST_BAD)
                EngMgr_StartKind(EKIND_BUILTIN)
            End If
        Else
            gEngNotice = Tr(gEng.errKey)
            Ui_Toast(gEngNotice, TOAST_BAD)
        End If
    End If
    If gEng.state = ENG_THINKING OrElse gEng.state = ENG_STARTING Then gUi.anim = 1
End Sub

Sub EngMgr_Restart()
    Eng_Quit(gEng)
    gEngNotice = ""
    EngMgr_Ensure()
End Sub

Function EngMgr_Name() As String
    If gEng.name <> "" Then Return gEng.name
    Return IIf(gEngKind = EKIND_BUILTIN, "Chess Teacher Engine", Tr("eng.external"))
End Function

Sub EngMgr_Shutdown()
    Eng_Quit(gEng)
End Sub
