' ai.bas - provider requests, response parsing, background requests
#include once "ai.bi"
#include once "json.bi"

Function Ai_ProviderId(ByVal p As Long) As String
    Select Case p
    Case AIP_ANTHROPIC: Return "anthropic"
    Case AIP_OPENAI: Return "openai"
    Case AIP_OLLAMA: Return "ollama"
    End Select
    Return "compatible"
End Function

' Defaults from the providers' documentation at the time of writing; the user can change them.
Function Ai_DefaultModel(ByVal p As Long) As String
    Select Case p
    Case AIP_ANTHROPIC: Return "claude-opus-5-5"
    Case AIP_OPENAI: Return "gpt-6-astra"
    Case AIP_OLLAMA: Return "llama3.2"
    End Select
    Return ""
End Function

Function Ai_DefaultUrl(ByVal p As Long) As String
    Select Case p
    Case AIP_ANTHROPIC: Return "https://api.anthropic.com/v1/messages"
    Case AIP_OPENAI: Return "https://api.openai.com/v1/responses"
    Case AIP_OLLAMA: Return "http://localhost:11434"
    End Select
    Return "http://localhost:11434/v1"
End Function

Function Ai_NeedsKey(ByVal p As Long) As Boolean
    Return p = AIP_ANTHROPIC OrElse p = AIP_OPENAI
End Function

Sub Ai_Defaults(ByRef c As AiConfig)
    c.enabled = 0
    c.provider = AIP_ANTHROPIC
    For p As Long = 0 To AIP_COUNT - 1
        c.model(p) = Ai_DefaultModel(p)
        c.baseUrl(p) = Ai_DefaultUrl(p)
        c.consent(p) = 0
    Next
    c.timeoutSec = 90
End Sub

' Claude models that accept the server-side refusal fallback ("default" mode) and the effort setting
Private Function AnthropicFallbackModel(ByRef m As String) As Boolean
    Return m = "claude-fable-5-1" OrElse m = "claude-opus-5-5" OrElse m = "claude-opus-5" OrElse m = "claude-sonnet-5-5"
End Function

Private Function AnthropicEffortModel(ByRef m As String) As Boolean
    Return AnthropicFallbackModel(m) OrElse m = "claude-haiku-5-5" OrElse m = "claude-fable-5" OrElse m = "claude-opus-4-8" OrElse m = "claude-opus-4-7" OrElse m = "claude-sonnet-5"
End Function

Private Function TrimSlash(ByRef u As String) As String
    Dim As String r = Trim(u)
    While Right(r, 1) = "/": r = Left(r, Len(r) - 1): Wend
    Return r
End Function

Sub Ai_BuildRequest(ByRef c As AiConfig, ByRef secret As String, ByRef systemText As String, ByRef userText As String, ByRef url As String, ByRef headers As String, ByRef body As String)
    Dim As Long p = c.provider
    Dim As String model = Trim(c.model(p))
    Dim As String nl = Chr(10)
    Select Case p
    Case AIP_ANTHROPIC
        ' POST /v1/messages (Claude API, raw HTTP)
        url = IIf(Trim(c.baseUrl(p)) <> "", Trim(c.baseUrl(p)), Ai_DefaultUrl(p))
        headers = "content-type: application/json" & nl & "x-api-key: " & secret & nl & "anthropic-version: 2026-10-21"
        body = "{""model"":" & Json_Escape(model) & ",""max_tokens"":16000"
        If AnthropicFallbackModel(model) Then
            ' a request declined by a safety classifier is retried server-side on a suitable model
            headers &= nl & "anthropic-beta: server-side-fallback-2026-07-01"
            body &= ",""fallbacks"":""default"""
        End If
        ' short explanations: low effort keeps answers quick
        If AnthropicEffortModel(model) Then body &= ",""output_config"":{""effort"":""low""}"
        body &= ",""system"":" & Json_Escape(systemText) & ",""messages"":[{""role"":""user"",""content"":" & Json_Escape(userText) & "}]}"
    Case AIP_OPENAI, AIP_COMPAT
        ' POST /v1/responses (Responses API)
        If p = AIP_OPENAI Then
            url = IIf(Trim(c.baseUrl(p)) <> "", Trim(c.baseUrl(p)), Ai_DefaultUrl(p))
        Else
            url = TrimSlash(c.baseUrl(p)) & "/responses"
        End If
        headers = "Content-Type: application/json"
        ' a local OpenAI-compatible server needs a key value but may ignore it
        If secret <> "" Then headers &= nl & "Authorization: Bearer " & secret Else If p = AIP_COMPAT Then headers &= nl & "Authorization: Bearer ollama"
        body = "{""model"":" & Json_Escape(model) & ",""instructions"":" & Json_Escape(systemText) & ",""input"":" & Json_Escape(userText) & "}"
    Case Else
        ' Ollama: POST /api/chat, not streamed
        url = TrimSlash(c.baseUrl(p)) & "/api/chat"
        headers = "Content-Type: application/json"
        body = "{""model"":" & Json_Escape(model) & ",""stream"":false,""messages"":[{""role"":""system"",""content"":" & Json_Escape(systemText) & "},{""role"":""user"",""content"":" & Json_Escape(userText) & "}]}"
    End Select
End Sub

Function Ai_Redact(ByRef s As String, ByRef secret As String) As String
    If secret = "" OrElse Len(secret) < 4 Then Return s
    Dim As String r = s
    Dim As Long k = InStr(r, secret)
    While k > 0
        r = Left(r, k - 1) & "***" & Mid(r, k + Len(secret))
        k = InStr(r, secret)
    Wend
    Return r
End Function

Private Function ErrMessage(ByRef d As JsonDoc) As String
    ' {"error":{"message":...}} (Anthropic, OpenAI) or {"error":"..."} (Ollama)
    Dim As Long e = Json_Path(d, "error")
    If e < 0 Then Return ""
    If d.nodes(e).kind = JT_STR Then Return d.nodes(e).sval
    Return Json_Str(d, Json_Get(d, e, "message"))
End Function

Sub Ai_ParseResponse(ByVal provider As Long, ByVal status As Long, ByRef body As String, ByRef text As String, ByRef errKey As String, ByRef detail As String)
    text = "": errKey = "": detail = ""
    Dim As JsonDoc d
    Dim As Long ok = IIf(Json_Parse(body, d), 1, 0)
    If status <> 200 Then
        Select Case status
        Case 401, 403: errKey = "ai.err.auth"
        Case 404: errKey = "ai.err.notfound"
        Case 429: errKey = "ai.err.rate"
        Case 500 To 599: errKey = "ai.err.server"
        Case Else: errKey = "ai.err.http"
        End Select
        detail = "HTTP " & status
        If ok Then
            Dim As String m = ErrMessage(d)
            If m <> "" Then detail &= ": " & Left(m, 300)
        End If
        Exit Sub
    End If
    If ok = 0 Then errKey = "ai.err.format": detail = d.err: Exit Sub
    Select Case provider
    Case AIP_ANTHROPIC
        ' check the stop reason before reading the content
        Dim As String sr = Json_Str(d, Json_Path(d, "stop_reason"))
        If sr = "refusal" Then errKey = "ai.err.refused": Exit Sub
        Dim As Long ct = Json_Path(d, "content")
        Dim As Long c = IIf(ct >= 0, d.nodes(ct).firstChild, -1)
        While c >= 0
            If Json_Str(d, Json_Get(d, c, "type")) = "text" Then text &= Json_Str(d, Json_Get(d, c, "text"))
            c = d.nodes(c).nextSibling
        Wend
        If sr = "max_tokens" AndAlso text <> "" Then text &= " ..."
    Case AIP_OPENAI, AIP_COMPAT
        Dim As String m = ErrMessage(d)
        If m <> "" Then errKey = "ai.err.server": detail = Left(m, 300): Exit Sub
        ' output[] may hold reasoning and other items: collect message -> output_text parts
        Dim As Long op = Json_Path(d, "output")
        Dim As Long it = IIf(op >= 0, d.nodes(op).firstChild, -1)
        While it >= 0
            If Json_Str(d, Json_Get(d, it, "type")) = "message" Then
                Dim As Long cc = Json_Get(d, it, "content")
                Dim As Long q = IIf(cc >= 0, d.nodes(cc).firstChild, -1)
                While q >= 0
                    Select Case Json_Str(d, Json_Get(d, q, "type"))
                    Case "output_text": text &= Json_Str(d, Json_Get(d, q, "text"))
                    Case "refusal": If text = "" Then errKey = "ai.err.refused"
                    End Select
                    q = d.nodes(q).nextSibling
                Wend
            End If
            it = d.nodes(it).nextSibling
        Wend
        If errKey <> "" AndAlso text <> "" Then errKey = ""
        If errKey <> "" Then Exit Sub
    Case Else
        Dim As String m = ErrMessage(d)
        If m <> "" Then errKey = "ai.err.server": detail = Left(m, 300): Exit Sub
        text = Json_Str(d, Json_Path(d, "message.content"))
    End Select
    text = Ai_CleanText(text)
    If text = "" Then errKey = "ai.err.empty"
End Sub

' The interface renders **bold** and `notation`; other Markdown marks are removed.
Function Ai_CleanText(ByRef s As String) As String
    Dim As String r, ln
    Dim As String t = s & Chr(10)
    Dim As Long a = 1
    While a <= Len(t)
        Dim As Long b = InStr(a, t, Chr(10))
        ln = Mid(t, a, b - a)
        a = b + 1
        If Right(ln, 1) = Chr(13) Then ln = Left(ln, Len(ln) - 1)
        Dim As String tl = LTrim(ln)
        If Left(tl, 3) = "```" Then Continue While
        While Left(tl, 1) = "#": tl = Mid(tl, 2): Wend
        If Left(tl, 2) = "- " OrElse Left(tl, 2) = "* " Then tl = Chr(&hE2, &h80, &hA2) & " " & Mid(tl, 3)
        r &= LTrim(tl) & Chr(10)
    Wend
    ' collapse empty lines
    While InStr(r, Chr(10, 10, 10)) > 0
        Dim As Long k = InStr(r, Chr(10, 10, 10))
        r = Left(r, k) & Mid(r, k + 2)
    Wend
    ' a backtick count must be even for the renderer
    Dim As Long bt = 0
    For k As Long = 0 To Len(r) - 1
        If r[k] = 96 Then bt += 1
    Next
    If bt Mod 2 = 1 Then
        Dim As Long k = InStrRev(r, "`")
        r = Left(r, k - 1) & Mid(r, k + 1)
    End If
    Return Trim(r, Any Chr(10, 13, 32))
End Function

' ---------------- background request ----------------

Private Sub Worker(ByVal arg As Any Ptr)
    Dim As AiJob Ptr j = arg
    Dim As HttpResult res
    Http_Post(j->url, j->headers, j->body, j->timeoutSec, @j->cancelFlag, res)
    Dim As String tx, ek, dt
    If res.errKey <> "" Then
        ek = res.errKey: dt = res.detail
    Else
        Ai_ParseResponse(j->provider, res.status, res.body, tx, ek, dt)
    End If
    MutexLock(j->mutex)
    ' a job that was already stopped (cancel, time limit) keeps its result
    If j->state = AI_RUNNING Then
        j->text = tx
        j->errKey = ek
        j->detail = Ai_Redact(dt, j->secret)
        j->state = IIf(ek = "", AI_DONE, IIf(ek = "ai.err.cancelled", AI_CANCELLED, AI_FAILED))
    End If
    j->threadAlive = 0
    MutexUnlock(j->mutex)
End Sub

Function Ai_Start(ByRef job As AiJob, ByRef c As AiConfig, ByRef secret As String, ByRef systemText As String, ByRef userText As String) As Boolean
    If job.mutex = 0 Then job.mutex = MutexCreate()
    ' a cancelled request may still be finishing
    If job.threadAlive Then Return False
    If job.thread Then ThreadWait(job.thread): job.thread = 0
    job.provider = c.provider
    job.timeoutSec = IIf(c.timeoutSec >= 1, c.timeoutSec, 60)
    job.secret = secret
    Ai_BuildRequest(c, secret, systemText, userText, job.url, job.headers, job.body)
    job.text = "": job.errKey = "": job.detail = ""
    job.cancelFlag = 0
    job.state = AI_RUNNING
    job.threadAlive = 1
    job.startedAt = Timer
    job.thread = ThreadCreate(@Worker, @job, 1024 * 1024)
    If job.thread = 0 Then job.threadAlive = 0: job.state = AI_FAILED: job.errKey = "ai.err.nohttp": Return False
    Return True
End Function

Function Ai_Poll(ByRef job As AiJob) As Long
    If job.mutex = 0 Then Return job.state
    MutexLock(job.mutex)
    ' the time limit is enforced here as well, whatever the network layer does
    If job.state = AI_RUNNING AndAlso Timer - job.startedAt > job.timeoutSec + 2 Then
        job.state = AI_FAILED: job.errKey = "ai.err.timeout": job.cancelFlag = 1
    End If
    Dim As Long st = job.state, alive = job.threadAlive
    MutexUnlock(job.mutex)
    If alive = 0 AndAlso job.thread <> 0 Then ThreadWait(job.thread): job.thread = 0
    Return st
End Function

Sub Ai_Cancel(ByRef job As AiJob)
    job.cancelFlag = 1
    If job.mutex Then MutexLock(job.mutex)
    If job.state = AI_RUNNING Then job.state = AI_CANCELLED: job.errKey = "ai.err.cancelled"
    If job.mutex Then MutexUnlock(job.mutex)
End Sub
