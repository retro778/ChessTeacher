' http.bi - minimal HTTPS POST for the optional AI tutor (GUI-free, blocking: call from a thread).
' Linux: libcurl loaded at run time (no build dependency). Windows: WinHTTP (part of Windows).
#pragma once

Type HttpResult
    status As Long          ' HTTP status code, 0 = no response
    body As String
    errKey As String        ' "" or ai.err.* translation key
    detail As String        ' technical detail for the log (never contains credentials)
End Type

Declare Function Http_Available() As Boolean
' headers: "Name: value" lines separated by Chr(10). cancelFlag: set to 1 from another thread to abort.
Declare Sub Http_Post(ByRef url As String, ByRef headers As String, ByRef body As String, ByVal timeoutSec As Long, ByVal cancelFlag As Long Ptr, ByRef res As HttpResult)
