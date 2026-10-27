' fake_engine.bas - a deliberately misbehaving UCI "engine" for tests.
' Behaviour selected by the environment variable FAKE_ENGINE_MODE:
'   normal   answers correctly, plays the first legal move
'   silent   never answers anything
'   crash    answers the handshake, exits when it receives "go"
'   illegal  answers "bestmove a1a1"
'   nostop   searches "forever" and ignores "stop"
'   exit     exits at once (like a build that needs CPU instructions the machine lacks)
#include once "../src/rules.bi"
#include once "crt/stdio.bi"

' output must be flushed: on Windows, Print into a pipe is buffered until exit
Sub Say(ByRef t As String)
    Print t
    fflush(stdout)
End Sub

Ch_Init()
Dim As String mode = Environ("FAKE_ENGINE_MODE")
If mode = "" Then mode = "normal"
If mode = "exit" Then End 4
Dim As ChPos p
Pos_SetStart(p)
Dim As String ln
Dim As ZString * 8192 buf
Do
    ' fgets works with pipes on every platform (FreeBASIC's Line Input expects a console on Windows)
    If fgets(@buf, 8192, stdin) = 0 Then End 0
    ln = Trim(buf, Any !" \r\n")
    If mode = "silent" Then
        If ln = "quit" Then End 0
        Continue Do
    End If
    Dim As String cmd = ln
    If Left(cmd, 3) = "uci" AndAlso Len(cmd) = 3 Then
        Say "id name FakeEngine " & mode
        Say "id author tests"
        Say "option name Hash type spin default 16 min 1 max 64"
        Say "uciok"
    ElseIf cmd = "isready" Then
        Say "readyok"
    ElseIf Left(cmd, 8) = "position" Then
        Dim As String e
        Dim As Long pf = InStr(cmd, "fen ")
        Dim As Long pm = InStr(cmd, " moves ")
        If pf > 0 Then
            Dim As String fen = IIf(pm > 0, Mid(cmd, pf + 4, pm - pf - 4), Mid(cmd, pf + 4))
            Pos_FromFEN(p, fen, e)
        Else
            Pos_SetStart(p)
        End If
        If pm > 0 Then
            Dim As String mv = Mid(cmd, pm + 7) & " "
            Dim As Long a = 1
            While a <= Len(mv)
                Dim As Long b = InStr(a, mv, " ")
                Dim As ChMove m
                If b > a AndAlso Mv_FromUCI(p, Mid(mv, a, b - a), m) Then Pos_MakeMove(p, m)
                a = b + 1
            Wend
        End If
    ElseIf Left(cmd, 2) = "go" Then
        Select Case mode
        Case "crash": End 3
        Case "illegal"
            Say "info depth 1 score cp 0 pv a1a1"
            Say "bestmove a1a1"
        Case "nostop"
            ' never answers this search
        Case Else
            Dim As ChMoveList ml
            Pos_GenLegal(p, ml)
            If ml.count > 0 Then
                Say "info depth 1 score cp 12 nodes 20 pv " & Mv_ToUCI(ml.m(0))
                Say "bestmove " & Mv_ToUCI(ml.m(0))
            Else
                Say "bestmove (none)"
            End If
        End Select
    ElseIf cmd = "quit" Then
        End 0
    End If
Loop
