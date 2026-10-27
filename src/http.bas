' http.bas - HTTPS POST via libcurl (Linux) or WinHTTP (Windows), both loaded at run time
#include once "http.bi"

#ifdef __FB_WIN32__
#include once "windows.bi"

Dim Shared As Any Ptr whLib
Dim Shared As Function Stdcall (ByVal As WString Ptr, ByVal As ULong, ByVal As WString Ptr, ByVal As WString Ptr, ByVal As ULong) As Any Ptr pOpen
Dim Shared As Function Stdcall (ByVal As Any Ptr, ByVal As WString Ptr, ByVal As UShort, ByVal As ULong) As Any Ptr pConnect
Dim Shared As Function Stdcall (ByVal As Any Ptr, ByVal As WString Ptr, ByVal As WString Ptr, ByVal As WString Ptr, ByVal As WString Ptr, ByVal As Any Ptr, ByVal As ULong) As Any Ptr pOpenRequest
Dim Shared As Function Stdcall (ByVal As Any Ptr, ByVal As Long, ByVal As Long, ByVal As Long, ByVal As Long) As Long pSetTimeouts
Dim Shared As Function Stdcall (ByVal As Any Ptr, ByVal As WString Ptr, ByVal As ULong, ByVal As Any Ptr, ByVal As ULong, ByVal As ULong, ByVal As UInteger) As Long pSend
Dim Shared As Function Stdcall (ByVal As Any Ptr, ByVal As Any Ptr) As Long pReceive
Dim Shared As Function Stdcall (ByVal As Any Ptr, ByVal As ULong, ByVal As WString Ptr, ByVal As Any Ptr, ByVal As ULong Ptr, ByVal As ULong Ptr) As Long pQuery
Dim Shared As Function Stdcall (ByVal As Any Ptr, ByVal As ULong Ptr) As Long pAvail
Dim Shared As Function Stdcall (ByVal As Any Ptr, ByVal As Any Ptr, ByVal As ULong, ByVal As ULong Ptr) As Long pRead
Dim Shared As Function Stdcall (ByVal As Any Ptr) As Long pClose

Private Function LoadWinHttp() As Boolean
    If whLib Then Return True
    whLib = DyLibLoad("winhttp.dll")
    If whLib = 0 Then Return False
    pOpen = DyLibSymbol(whLib, "WinHttpOpen"): pConnect = DyLibSymbol(whLib, "WinHttpConnect")
    pOpenRequest = DyLibSymbol(whLib, "WinHttpOpenRequest"): pSetTimeouts = DyLibSymbol(whLib, "WinHttpSetTimeouts")
    pSend = DyLibSymbol(whLib, "WinHttpSendRequest"): pReceive = DyLibSymbol(whLib, "WinHttpReceiveResponse")
    pQuery = DyLibSymbol(whLib, "WinHttpQueryHeaders"): pAvail = DyLibSymbol(whLib, "WinHttpQueryDataAvailable")
    pRead = DyLibSymbol(whLib, "WinHttpReadData"): pClose = DyLibSymbol(whLib, "WinHttpCloseHandle")
    If pOpen = 0 OrElse pConnect = 0 OrElse pOpenRequest = 0 OrElse pSend = 0 OrElse pReceive = 0 OrElse pQuery = 0 OrElse pAvail = 0 OrElse pRead = 0 OrElse pClose = 0 OrElse pSetTimeouts = 0 Then
        DyLibFree(whLib): whLib = 0
        Return False
    End If
    Return True
End Function

Private Function W(ByRef s As String) As WString Ptr
    Dim As Long n = MultiByteToWideChar(CP_UTF8, 0, StrPtr(s), -1, 0, 0)
    Dim As WString Ptr p = Callocate((n + 2) * SizeOf(WString))
    If n > 0 Then MultiByteToWideChar(CP_UTF8, 0, StrPtr(s), -1, p, n)
    Return p
End Function

Function Http_Available() As Boolean
    Return LoadWinHttp()
End Function

' Watchdog: WinHTTP calls block; closing the request handle is the documented way to abort them.
Type WatchCtx
    flag As Long Ptr
    hReq As Any Ptr
    deadline As Double
    stopNow As Long
    closed As Long
    timedOut As Long
End Type

Private Sub Watchdog(ByVal arg As Any Ptr)
    Dim As WatchCtx Ptr wcx = arg
    While wcx->stopNow = 0
        If *wcx->flag <> 0 OrElse Timer > wcx->deadline Then
            If Timer > wcx->deadline Then wcx->timedOut = 1
            wcx->closed = 1
            pClose(wcx->hReq)
            Exit While
        End If
        Sleep 50, 1
    Wend
End Sub

Sub Http_Post(ByRef url As String, ByRef headers As String, ByRef body As String, ByVal timeoutSec As Long, ByVal cancelFlag As Long Ptr, ByRef res As HttpResult)
    res.status = 0: res.body = "": res.errKey = "": res.detail = ""
    If Not LoadWinHttp() Then res.errKey = "ai.err.nohttp": Exit Sub
    ' split the URL: scheme://host[:port]/path
    Dim As Long secure = IIf(LCase(Left(url, 8)) = "https://", 1, 0)
    Dim As String rest = Mid(url, IIf(secure, 9, 8))
    If LCase(Left(url, 7)) <> "http://" AndAlso secure = 0 Then res.errKey = "ai.err.url": Exit Sub
    Dim As Long sl = InStr(rest, "/")
    Dim As String hostPort = IIf(sl > 0, Left(rest, sl - 1), rest), path = IIf(sl > 0, Mid(rest, sl), "/")
    Dim As Long port = IIf(secure, 443, 80)
    Dim As Long cp = InStrRev(hostPort, ":")
    If cp > 0 Then port = ValInt(Mid(hostPort, cp + 1)): hostPort = Left(hostPort, cp - 1)
    Dim As WString Ptr wAgent = W("ChessTeacher/1.0"), wHost = W(hostPort), wPath = W(path), wVerb = W("POST")
    Dim As String hdr = headers
    ' WinHTTP wants CRLF-separated headers
    Dim As String crlf
    For k As Long = 0 To Len(hdr) - 1
        If hdr[k] = 10 Then crlf &= Chr(13, 10) Else crlf &= Chr(hdr[k])
    Next
    Dim As WString Ptr wHdr = W(crlf)
    Dim As Any Ptr hSess = pOpen(wAgent, 0, 0, 0, 0)
    Dim As Any Ptr hConn, hReq, wd
    Dim As WatchCtx wc
    Dim As ULong st = 0, sz = 4
    If hSess = 0 Then res.errKey = "ai.err.connect": GoTo done
    hConn = pConnect(hSess, wHost, CUShort(port), 0)
    If hConn = 0 Then res.errKey = "ai.err.connect": GoTo done
    hReq = pOpenRequest(hConn, wVerb, wPath, 0, 0, 0, IIf(secure, &h00800000, 0))
    If hReq = 0 Then res.errKey = "ai.err.connect": GoTo done
    pSetTimeouts(hReq, 10000, 10000, timeoutSec * 1000, timeoutSec * 1000)
    If *cancelFlag Then res.errKey = "ai.err.cancelled": GoTo done
    wc.flag = cancelFlag: wc.hReq = hReq: wc.deadline = Timer + timeoutSec
    wd = ThreadCreate(@Watchdog, @wc, 65536)
    If pSend(hReq, wHdr, &hFFFFFFFF, StrPtr(body), Len(body), Len(body), 0) = 0 Then
        res.errKey = IIf(*cancelFlag, "ai.err.cancelled", IIf(wc.timedOut, "ai.err.timeout", "ai.err.connect")): res.detail = "send " & GetLastError(): GoTo done
    End If
    If pReceive(hReq, 0) = 0 Then
        Dim As ULong le = GetLastError()
        res.errKey = IIf(*cancelFlag, "ai.err.cancelled", IIf(le = 12002 OrElse wc.timedOut <> 0, "ai.err.timeout", "ai.err.connect")): res.detail = "receive " & le: GoTo done
    End If
    pQuery(hReq, 19 Or &h20000000, 0, @st, @sz, 0)
    res.status = st
    Do
        If *cancelFlag Then res.errKey = "ai.err.cancelled": Exit Do
        Dim As ULong avail = 0
        If pAvail(hReq, @avail) = 0 Then res.errKey = IIf(wc.timedOut, "ai.err.timeout", IIf(*cancelFlag, "ai.err.cancelled", "ai.err.connect")): Exit Do
        If avail = 0 Then Exit Do
        Dim As String buf = Space(avail)
        Dim As ULong got = 0
        If pRead(hReq, StrPtr(buf), avail, @got) = 0 Then res.errKey = "ai.err.connect": Exit Do
        res.body &= Left(buf, got)
        If Len(res.body) > 4000000 Then res.errKey = "ai.err.toolarge": Exit Do
    Loop
done:
    If wd Then wc.stopNow = 1: ThreadWait(wd)
    If hReq AndAlso wc.closed = 0 Then pClose(hReq)
    If hConn Then pClose(hConn)
    If hSess Then pClose(hSess)
    Deallocate(wAgent): Deallocate(wHost): Deallocate(wPath): Deallocate(wVerb): Deallocate(wHdr)
End Sub

#else
' ---------------- Linux: libcurl ----------------
#include once "crt/string.bi"

Const CURLOPT_WRITEDATA_ = 10001
Const CURLOPT_URL_ = 10002
Const CURLOPT_WRITEFUNCTION_ = 20011
Const CURLOPT_TIMEOUT_ = 13
Const CURLOPT_POSTFIELDS_ = 10015
Const CURLOPT_USERAGENT_ = 10018
Const CURLOPT_HTTPHEADER_ = 10023
Const CURLOPT_NOPROGRESS_ = 43
Const CURLOPT_POST_ = 47
Const CURLOPT_XFERINFODATA_ = 10057
Const CURLOPT_POSTFIELDSIZE_ = 60
Const CURLOPT_CONNECTTIMEOUT_ = 78
Const CURLOPT_NOSIGNAL_ = 99
Const CURLOPT_XFERINFOFUNCTION_ = 20219
Const CURLINFO_RESPONSE_CODE_ = &h200002
Const CURLE_OK_ = 0
Const CURLE_COULDNT_RESOLVE_HOST_ = 6
Const CURLE_COULDNT_CONNECT_ = 7
Const CURLE_OPERATION_TIMEDOUT_ = 28
Const CURLE_ABORTED_BY_CALLBACK_ = 42

Dim Shared As Any Ptr curlLib
Dim Shared As Function Cdecl () As Any Ptr cInit
Dim Shared As Function Cdecl (ByVal As Any Ptr, ByVal As Long, ...) As Long cSetopt
Dim Shared As Function Cdecl (ByVal As Any Ptr) As Long cPerform
Dim Shared As Function Cdecl (ByVal As Any Ptr, ByVal As Long, ...) As Long cGetinfo
Dim Shared As Sub Cdecl (ByVal As Any Ptr) cCleanup
Dim Shared As Function Cdecl (ByVal As Any Ptr, ByVal As ZString Ptr) As Any Ptr cSlistAppend
Dim Shared As Sub Cdecl (ByVal As Any Ptr) cSlistFree
Dim Shared As Function Cdecl (ByVal As Long) As ZString Ptr cStrerror
Dim Shared As Function Cdecl (ByVal As Integer) As Long cGlobalInit

Private Function LoadCurl() As Boolean
    If curlLib Then Return True
    Dim As String cands(0 To 2) = {"libcurl.so.4", "libcurl-gnutls.so.4", "libcurl.so"}
    For i As Long = 0 To 2
        curlLib = DyLibLoad(cands(i))
        If curlLib Then Exit For
    Next
    If curlLib = 0 Then Return False
    cInit = DyLibSymbol(curlLib, "curl_easy_init"): cSetopt = DyLibSymbol(curlLib, "curl_easy_setopt")
    cPerform = DyLibSymbol(curlLib, "curl_easy_perform"): cGetinfo = DyLibSymbol(curlLib, "curl_easy_getinfo")
    cCleanup = DyLibSymbol(curlLib, "curl_easy_cleanup"): cSlistAppend = DyLibSymbol(curlLib, "curl_slist_append")
    cSlistFree = DyLibSymbol(curlLib, "curl_slist_free_all"): cStrerror = DyLibSymbol(curlLib, "curl_easy_strerror")
    cGlobalInit = DyLibSymbol(curlLib, "curl_global_init")
    If cInit = 0 OrElse cSetopt = 0 OrElse cPerform = 0 OrElse cGetinfo = 0 OrElse cCleanup = 0 OrElse cSlistAppend = 0 OrElse cSlistFree = 0 OrElse cGlobalInit = 0 Then
        DyLibFree(curlLib): curlLib = 0
        Return False
    End If
    cGlobalInit(3)       ' CURL_GLOBAL_ALL
    Return True
End Function

Function Http_Available() As Boolean
    Return LoadCurl()
End Function

Type WriteCtx
    body As String Ptr
    tooLarge As Long
End Type

Private Function OnWrite Cdecl (ByVal ptr1 As ZString Ptr, ByVal size As UInteger, ByVal nmemb As UInteger, ByVal ud As Any Ptr) As UInteger
    Dim As WriteCtx Ptr c = ud
    Dim As UInteger n = size * nmemb
    If Len(*c->body) + n > 4000000 Then c->tooLarge = 1: Return 0
    Dim As String chunk = Space(n)
    If n > 0 Then memcpy(StrPtr(chunk), ptr1, n)
    *c->body &= chunk
    Return n
End Function

' progress callback: a non-zero return aborts the transfer (cancellation)
Private Function OnProgress Cdecl (ByVal ud As Any Ptr, ByVal dlt As LongInt, ByVal dln As LongInt, ByVal ult As LongInt, ByVal uln As LongInt) As Long
    Dim As Long Ptr flag = ud
    If flag <> 0 AndAlso *flag <> 0 Then Return 1
    Return 0
End Function

Sub Http_Post(ByRef url As String, ByRef headers As String, ByRef body As String, ByVal timeoutSec As Long, ByVal cancelFlag As Long Ptr, ByRef res As HttpResult)
    res.status = 0: res.body = "": res.errKey = "": res.detail = ""
    If Not LoadCurl() Then res.errKey = "ai.err.nohttp": Exit Sub
    If LCase(Left(url, 8)) <> "https://" AndAlso LCase(Left(url, 7)) <> "http://" Then res.errKey = "ai.err.url": Exit Sub
    Dim As Any Ptr h = cInit()
    If h = 0 Then res.errKey = "ai.err.nohttp": Exit Sub
    Dim As Any Ptr lst = 0
    Dim As String hl = headers & Chr(10)
    Dim As Long a = 1
    While a <= Len(hl)
        Dim As Long b = InStr(a, hl, Chr(10))
        Dim As String one = Mid(hl, a, b - a)
        If one <> "" Then lst = cSlistAppend(lst, StrPtr(one))
        a = b + 1
    Wend
    Dim As String u = url, agent = "ChessTeacher/1.0"
    Dim As WriteCtx ctx
    ctx.body = @res.body
    cSetopt(h, CURLOPT_URL_, StrPtr(u))
    cSetopt(h, CURLOPT_USERAGENT_, StrPtr(agent))
    cSetopt(h, CURLOPT_NOSIGNAL_, CInt(1))
    cSetopt(h, CURLOPT_POST_, CInt(1))
    cSetopt(h, CURLOPT_POSTFIELDS_, StrPtr(body))
    cSetopt(h, CURLOPT_POSTFIELDSIZE_, CInt(Len(body)))
    If lst Then cSetopt(h, CURLOPT_HTTPHEADER_, lst)
    cSetopt(h, CURLOPT_WRITEFUNCTION_, @OnWrite)
    cSetopt(h, CURLOPT_WRITEDATA_, @ctx)
    cSetopt(h, CURLOPT_CONNECTTIMEOUT_, CInt(15))
    cSetopt(h, CURLOPT_TIMEOUT_, CInt(timeoutSec))
    cSetopt(h, CURLOPT_NOPROGRESS_, CInt(0))
    cSetopt(h, CURLOPT_XFERINFOFUNCTION_, @OnProgress)
    cSetopt(h, CURLOPT_XFERINFODATA_, cancelFlag)
    Dim As Long rc = cPerform(h)
    Dim As Integer code = 0
    cGetinfo(h, CURLINFO_RESPONSE_CODE_, @code)
    res.status = code
    If rc <> CURLE_OK_ Then
        Select Case rc
        Case CURLE_ABORTED_BY_CALLBACK_: res.errKey = "ai.err.cancelled"
        Case CURLE_OPERATION_TIMEDOUT_: res.errKey = "ai.err.timeout"
        Case CURLE_COULDNT_RESOLVE_HOST_, CURLE_COULDNT_CONNECT_: res.errKey = "ai.err.connect"
        Case Else: res.errKey = IIf(ctx.tooLarge, "ai.err.toolarge", "ai.err.connect")
        End Select
        If cStrerror Then res.detail = "curl " & rc & ": " & *cStrerror(rc)
    End If
    If lst Then cSlistFree(lst)
    cCleanup(h)
End Sub
#endif
