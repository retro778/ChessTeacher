' ai.bi - optional AI tutor providers (GUI-free). Off unless the user enables it.
' The AI only writes explanations; legality and evaluations always come from rules.bas and the engine.
' Request formats follow the providers' official documentation (see docs/AI.md).
#pragma once
#include once "http.bi"

Const AIP_ANTHROPIC = 0
Const AIP_OPENAI = 1
Const AIP_OLLAMA = 2       ' local Ollama, native /api/chat
Const AIP_COMPAT = 3       ' any server with the OpenAI Responses API (e.g. Ollama's /v1)
Const AIP_COUNT = 4

Const AI_IDLE = 0
Const AI_RUNNING = 1
Const AI_DONE = 2
Const AI_FAILED = 3
Const AI_CANCELLED = 4

Type AiConfig
    enabled As Long
    provider As Long
    model(0 To AIP_COUNT - 1) As String
    baseUrl(0 To AIP_COUNT - 1) As String
    timeoutSec As Long
    consent(0 To AIP_COUNT - 1) As Long   ' the user confirmed what is sent to this provider
End Type

Type AiJob
    state As Long
    cancelFlag As Long
    threadAlive As Long
    thread As Any Ptr
    mutex As Any Ptr
    provider As Long
    url As String
    headers As String
    body As String
    timeoutSec As Long
    secret As String          ' for redaction of error texts only
    text As String
    errKey As String
    detail As String
    startedAt As Double
End Type

Declare Function Ai_ProviderId(ByVal p As Long) As String
Declare Function Ai_DefaultModel(ByVal p As Long) As String
Declare Function Ai_DefaultUrl(ByVal p As Long) As String
Declare Function Ai_NeedsKey(ByVal p As Long) As Boolean
Declare Sub Ai_Defaults(ByRef c As AiConfig)
Declare Sub Ai_BuildRequest(ByRef c As AiConfig, ByRef secret As String, ByRef systemText As String, ByRef userText As String, ByRef url As String, ByRef headers As String, ByRef body As String)
Declare Sub Ai_ParseResponse(ByVal provider As Long, ByVal status As Long, ByRef body As String, ByRef text As String, ByRef errKey As String, ByRef detail As String)
Declare Function Ai_Redact(ByRef s As String, ByRef secret As String) As String
Declare Function Ai_CleanText(ByRef s As String) As String
Declare Function Ai_Start(ByRef job As AiJob, ByRef c As AiConfig, ByRef secret As String, ByRef systemText As String, ByRef userText As String) As Boolean
Declare Function Ai_Poll(ByRef job As AiJob) As Long
Declare Sub Ai_Cancel(ByRef job As AiJob)
