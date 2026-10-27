' test_ai.bas - AI provider requests against the local fake server (tests/fake_ai_server.py)
' The server must be running: build.sh starts it on port 18471 (no real service is contacted).
#include once "../src/ai.bi"
#include once "../src/keystore.bi"
#include once "../src/json.bi"
#include once "testutil.bi"

Dim Shared As String base1
base1 = "http://127.0.0.1:18471"
Const KEY1 = "test-key-123"

Dim Shared As Double lastWait     ' seconds until the program stopped waiting

Function Run1(ByRef c As AiConfig, ByRef secret As String, ByRef userText As String, ByRef errKey As String, ByRef detail As String, ByVal cancelAfter As Double = 0) As String
    Dim As AiJob j
    If Not Ai_Start(j, c, secret, "You are a chess coach. " & Chr(34) & "quotes" & Chr(34) & " and Hebrew: שח", userText) Then errKey = "start": Return ""
    Dim As Double t0 = Timer
    While Ai_Poll(j) = AI_RUNNING AndAlso Timer - t0 < 30
        If cancelAfter > 0 AndAlso Timer - t0 > cancelAfter Then Ai_Cancel(j)
        Sleep 20, 1
    Wend
    lastWait = Timer - t0
    ' let the worker thread finish before the next request
    Dim As Double t1 = Timer
    While j.threadAlive AndAlso Timer - t1 < 15
        Sleep 20, 1
    Wend
    Ai_Poll(j)
    errKey = j.errKey
    detail = j.detail
    Return j.text
End Function

Check(Http_Available(), "HTTP library available")
' wait for the server
Dim As AiConfig c
Ai_Defaults(c)
c.timeoutSec = 20
c.provider = AIP_OLLAMA: c.baseUrl(AIP_OLLAMA) = base1 & "/ollama"
Dim As String ek, dt, tx
For k As Long = 1 To 50
    tx = Run1(c, "", "ping", ek, dt)
    If ek = "" Then Exit For
    Sleep 100, 1
Next
Check(ek = "", "fake server answers (" & ek & " " & dt & ")")

' Anthropic
c.provider = AIP_ANTHROPIC: c.baseUrl(AIP_ANTHROPIC) = base1 & "/anthropic/v1/messages"
tx = Run1(c, KEY1, "Explain 1.e4", ek, dt)
CheckEq(tx, "Develop the knight to `f3`. **Good** idea.", "anthropic: text block read, thinking block ignored")
tx = Run1(c, KEY1, "ECHO", ek, dt)
Check(InStr(tx, "fallbacks=default") > 0 AndAlso InStr(tx, "effort=low") > 0 AndAlso InStr(tx, "beta=server-side-fallback-2026-07-01") > 0 AndAlso InStr(tx, "model=claude-opus-5-5") > 0, "anthropic: fallbacks, effort and beta header for claude-opus-5-5: " & tx)
c.model(AIP_ANTHROPIC) = "claude-haiku-4-5"
tx = Run1(c, KEY1, "ECHO", ek, dt)
Check(InStr(tx, "fallbacks=None") > 0 AndAlso InStr(tx, "effort=None") > 0 AndAlso InStr(tx, "beta=None") > 0, "anthropic: no fallbacks/effort for a model without them: " & tx)
c.model(AIP_ANTHROPIC) = Ai_DefaultModel(AIP_ANTHROPIC)
tx = Run1(c, KEY1, "please REFUSE", ek, dt)
CheckEq(ek, "ai.err.refused", "anthropic: refusal stop reason")
tx = Run1(c, "wrong-key-999", "hi", ek, dt)
CheckEq(ek, "ai.err.auth", "anthropic: 401 -> authentication error")
Check(InStr(dt, "wrong-key-999") = 0 AndAlso InStr(dt, "***") > 0, "key redacted from the error detail: " & dt)
tx = Run1(c, KEY1, "BOOM", ek, dt)
CheckEq(ek, "ai.err.server", "anthropic: 500 -> server error")
' timeout and cancellation
c.timeoutSec = 2
Dim As Double tt = Timer
tx = Run1(c, KEY1, "SLOW", ek, dt)
CheckEq(ek, "ai.err.timeout", "timeout reported")
Check(lastWait < 5.5, "timeout respected (" & CLng(lastWait * 10) / 10 & " s)")
c.timeoutSec = 20
tt = Timer
tx = Run1(c, KEY1, "SLOW", ek, dt, 0.5)
CheckEq(ek, "ai.err.cancelled", "cancel reported")
Check(lastWait < 1.5, "cancellation is quick (" & CLng(lastWait * 10) / 10 & " s)")

' OpenAI Responses API
c.provider = AIP_OPENAI: c.baseUrl(AIP_OPENAI) = base1 & "/openai/v1/responses"
tx = Run1(c, KEY1, "Explain", ek, dt)
CheckEq(tx, "Develop the knight to `f3`. **Good** idea.", "openai: output_text from the message item (reasoning item skipped)")
tx = Run1(c, "sk-bad-0000", "Explain", ek, dt)
Check(ek = "ai.err.auth" AndAlso InStr(dt, "sk-bad-0000") = 0, "openai: auth error, key redacted")
' OpenAI-compatible server without a key
c.provider = AIP_COMPAT: c.baseUrl(AIP_COMPAT) = base1 & "/compat/v1/"
c.model(AIP_COMPAT) = "llama3.2"
tx = Run1(c, "", "ECHO שלום", ek, dt)
Check(ek = "" AndAlso InStr(tx, "user=ECHO שלום") > 0, "compatible: UTF-8 round trip, trailing slash in base URL: " & tx)
' Ollama
c.provider = AIP_OLLAMA
tx = Run1(c, "", "Explain", ek, dt)
CheckEq(tx, "Develop the knight to `f3`. **Good** idea.", "ollama: message.content")
c.model(AIP_OLLAMA) = "missing"
tx = Run1(c, "", "Explain", ek, dt)
Check(ek = "ai.err.notfound" AndAlso InStr(dt, "not found") > 0, "ollama: model not found: " & dt)
' no server on that port
c.baseUrl(AIP_OLLAMA) = "http://127.0.0.1:18479"
tx = Run1(c, "", "Explain", ek, dt)
CheckEq(ek, "ai.err.connect", "connection refused")

' request bodies are valid JSON with the right shape (no network)
Dim As String u, h, b
Dim As JsonDoc d
Ai_Defaults(c)
c.provider = AIP_ANTHROPIC
Ai_BuildRequest(c, KEY1, "sys ""x""", "user" & Chr(10) & "line", u, h, b)
Check(Json_Parse(b, d) AndAlso Json_Str(d, Json_Path(d, "messages.0.content")) = "user" & Chr(10) & "line" AndAlso Json_Str(d, Json_Path(d, "system")) = "sys ""x""", "anthropic body is valid JSON")
CheckEq(u, "https://api.anthropic.com/v1/messages", "anthropic default URL")
Check(InStr(h, "anthropic-version: 2026-10-21") > 0 AndAlso InStr(h, "x-api-key: " & KEY1) > 0, "anthropic headers")
c.provider = AIP_OPENAI
Ai_BuildRequest(c, KEY1, "s", "u", u, h, b)
Check(CBool(u = "https://api.openai.com/v1/responses") AndAlso CBool(InStr(h, "Authorization: Bearer " & KEY1) > 0) AndAlso CBool(Json_Parse(b, d)) AndAlso CBool(Json_Str(d, Json_Path(d, "instructions")) = "s"), "openai request")
c.provider = AIP_OLLAMA
Ai_BuildRequest(c, "", "s", "u", u, h, b)
Check(CBool(u = "http://localhost:11434/api/chat") AndAlso CBool(InStr(h, "Authorization") = 0) AndAlso CBool(Json_Parse(b, d)) AndAlso CBool(Json_Str(d, Json_Path(d, "stream")) = "false"), "ollama request without a key")
' markdown cleanup
CheckEq(Ai_CleanText("## Plan" & Chr(10) & "- push `e4`" & Chr(10, 10, 10, 10) & "```" & Chr(10) & "**ok**"), "Plan" & Chr(10) & Chr(&hE2, &h80, &hA2) & " push `e4`" & Chr(10, 10) & "**ok**", "markdown cleaned")
CheckEq(Ai_CleanText("odd ` tick"), "odd  tick", "unbalanced backtick removed")
' session keys
Key_SetSession("openai", "abc123")
Dim As String sk
Check(Key_Get("openai", sk) = 1 AndAlso sk = "abc123", "session key")
Key_ForgetSession("openai")
Check(Key_Get("openai", sk) <> 1, "session key forgotten")
' the real keyring is only touched when asked for (it may show an unlock prompt)
If Environ("CHESSTEACHER_TEST_KEYRING") = "1" Then
    Print "  keyring: " & Key_SecureName() & " available=" & Key_SecureAvailable()
    If Key_SecureAvailable() Then
        Check(Key_StoreSecure("test-provider", "secret-xyz"), "keyring store")
        Check(Key_LoadSecure("test-provider", sk) AndAlso sk = "secret-xyz", "keyring load")
        Check(Key_DeleteSecure("test-provider") AndAlso Not Key_LoadSecure("test-provider", sk), "keyring delete")
    End If
End If
End Test_Finish("test_ai")
