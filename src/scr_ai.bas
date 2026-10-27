' scr_ai.bas - optional AI tutor: settings screen and the "ask the AI" dialog
' (included by chessteacher.bas). Everything here is opt-in; the program works fully without it.

Dim Shared As AiJob gAiJob
Dim Shared As String aiKeyInput, aiTestResult
Dim Shared As Long aiTestKind
Dim Shared As Long aiTesting
' ask dialog
Dim Shared As Long aiAskOpen, aiAskPreset, aiAskSent
Dim Shared As AiContext aiCtx
Dim Shared As String aiAskFree, aiAnswer, aiAskErr, aiAskQuestion

Private Function AiProvName(ByVal p As Long) As String
    Return Tr("ai.p." & Ai_ProviderId(p))
End Function

Private Function AiKeyStatus(ByVal p As Long) As String
    If Not Ai_NeedsKey(p) Then Return Tr("ai.key.notneeded")
    Dim As String k
    Select Case Key_Get(Ai_ProviderId(p), k)
    Case 1: Return Tr("ai.key.session")
    Case 2: Return TrF("ai.key.secure", Key_SecureName())
    End Select
    Return Tr("ai.key.none")
End Function

' Can a request be sent now? Returns "" or the reason (translation key).
Function Ai_Ready() As String
    Dim As AiConfig Ptr c = @gSet.ai
    If c->enabled = 0 Then Return "ai.notready.off"
    If c->consent(c->provider) = 0 Then Return "ai.notready.consent"
    If Trim(c->model(c->provider)) = "" Then Return "ai.notready.model"
    If Ai_NeedsKey(c->provider) Then
        Dim As String k
        If Key_Get(Ai_ProviderId(c->provider), k) = 0 Then Return "ai.notready.key"
    End If
    If Not Http_Available() Then Return "ai.err.nohttp"
    Return ""
End Function

Private Function AiSecret() As String
    Dim As String k
    If Ai_NeedsKey(gSet.ai.provider) OrElse gSet.ai.provider = AIP_COMPAT Then Key_Get(Ai_ProviderId(gSet.ai.provider), k)
    Return k
End Function

' ---------------- settings ----------------

Sub AiSettings_Frame()
    Dim As Long top = App_TopBar()
    Dim As Long m = Ui_S(18)
    Dim As Long pw = Ui_S(960)
    If pw > gCv.w - 2 * m Then pw = gCv.w - 2 * m
    Dim As Long px = (gCv.w - pw) \ 2, py = top + m, ph = gCv.h - top - 2 * m
    Ui_Panel(px, py, pw, ph)
    Dim As Long ix = px + Ui_S(20), iw = pw - Ui_S(40)
    Dim As Long bh = Ui_S(40), bgap = Ui_S(10)
    Dim As Long btnY = py + ph - Ui_S(14) - bh
    Static As Long contentH
    Dim As Long off = Ui_ScrollBegin("ai.set", px + 2, py + 2, pw - 4, btnY - Ui_S(10) - py, contentH)
    Dim As Long y = py + Ui_S(12) - off
    Dim As AiConfig Ptr c = @gSet.ai
    Dim As Long changed = 0
    Ui_Label(ix, y, iw, Ui_S(40), Tr("ai.title"), FS_TITLE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    y += Ui_S(46)
    y += Ui_TextBlock(ix, y, iw, Tr("ai.intro"), FS_SMALL, gTheme.textDim) + Ui_S(10)
    If Ui_Check("ai.enable", ix, y, iw, Ui_S(34), Tr("ai.enable"), c->enabled) Then changed = 1
    y += Ui_S(42)
    Dim As Long rh = Ui_S(38)
    Dim As Long prevP = c->provider
    Dim As String plist
    For p As Long = 0 To AIP_COUNT - 1: plist &= IIf(p > 0, "|", "") & AiProvName(p): Next
    If Ui_Choice("ai.provider", ix, y, iw, rh, Tr("ai.provider"), plist, c->provider) Then changed = 1
    If c->provider <> prevP Then aiKeyInput = "": aiTestResult = ""
    y += rh + Ui_S(8)
    Dim As Long p = c->provider
    Dim As Long labW = iw * 35 \ 100
    ' model and server address
    Ui_Label(Ui_MirX(ix, labW, ix, iw), y, labW, rh, Tr("ai.model"), FS_BODY, gTheme.text)
    If Ui_TextField("ai.model.f", Ui_MirX(ix + labW, iw - labW, ix, iw), y, iw - labW, rh, c->model(p), Ai_DefaultModel(p)) Then changed = 1
    y += rh + Ui_S(6)
    Ui_Label(Ui_MirX(ix, labW, ix, iw), y, labW, rh, Tr("ai.url"), FS_BODY, gTheme.text)
    If Ui_TextField("ai.url.f", Ui_MirX(ix + labW, iw - labW, ix, iw), y, iw - labW, rh, c->baseUrl(p), Ai_DefaultUrl(p)) Then changed = 1
    y += rh + Ui_S(4)
    y += Ui_TextBlock(ix, y, iw, Tr("ai.modelnote." & Ai_ProviderId(p)), FS_SMALL, gTheme.textDim) + Ui_S(8)
    If Ui_Slider("ai.timeout", ix, y, iw, rh, Tr("ai.timeout"), c->timeoutSec, 10, 300, "", " s") Then changed = 1
    y += rh + Ui_S(10)
    ' key
    If Ai_NeedsKey(p) OrElse p = AIP_COMPAT Then
        Ui_Label(ix, y, iw, Ui_S(26), Tr("ai.key") & "  " & AiKeyStatus(p), FS_BODY, gTheme.text, ALIGN_START, FACE_BOLD)
        y += Ui_S(30)
        Ui_TextField("ai.key.f", ix, y, iw, rh, aiKeyInput, Tr("ai.key.hint"), 1, 400)
        y += rh + Ui_S(6)
        Dim As Long cw = (iw - 2 * bgap) \ 3
        Dim As Long sec = IIf(Key_SecureAvailable(), 1, 0)
        Dim As String prov = Ai_ProviderId(p)
        If Ui_Button("ai.key.save", Ui_MirX(ix, cw, ix, iw), y, cw, Ui_S(36), Tr("ai.key.savesecure"), BTN_NORMAL, IIf(sec AndAlso Trim(aiKeyInput) <> "", 1, 0), Tr("tip.aikeysecure")) Then
            If Key_StoreSecure(prov, Trim(aiKeyInput)) Then
                Key_ForgetSession(prov)
                Ui_Toast(TrF("ai.key.saved", Key_SecureName()), TOAST_GOOD)
            Else
                Ui_Toast(Tr("ai.key.savefailed"), TOAST_BAD)
            End If
            aiKeyInput = ""
        End If
        If Ui_Button("ai.key.session", Ui_MirX(ix + cw + bgap, cw, ix, iw), y, cw, Ui_S(36), Tr("ai.key.usesession"), BTN_NORMAL, IIf(Trim(aiKeyInput) <> "", 1, 0), Tr("tip.aikeysession")) Then
            Key_SetSession(prov, Trim(aiKeyInput))
            aiKeyInput = ""
            Ui_Toast(Tr("ai.key.sessionset"), TOAST_GOOD)
        End If
        If Ui_Button("ai.key.del", Ui_MirX(ix + 2 * (cw + bgap), cw, ix, iw), y, cw, Ui_S(36), Tr("ai.key.remove"), BTN_DANGER, 1) Then
            Key_ForgetSession(prov)
            If sec Then Key_DeleteSecure(prov)
            Ui_Toast(Tr("ai.key.removed"), TOAST_GOOD)
        End If
        y += Ui_S(44)
        If sec = 0 Then y += Ui_TextBlock(ix, y, iw, Tr("ai.key.nosecure"), FS_SMALL, gTheme.warn) + Ui_S(6)
        y += Ui_TextBlock(ix, y, iw, Tr("ai.key.where." & prov), FS_SMALL, gTheme.textDim) + Ui_S(10)
    End If
    ' what is sent, consent
    Ui_Label(ix, y, iw, Ui_S(26), Tr("ai.privacy"), FS_BODY, gTheme.titleText, ALIGN_START, FACE_BOLD)
    y += Ui_S(30)
    y += Ui_TextBlock(ix, y, iw, TrF("ai.privacytext", AiProvName(p)), FS_SMALL, gTheme.text) + Ui_S(8)
    If Ui_Check("ai.consent", ix, y, iw, Ui_S(34), TrF("ai.consent", AiProvName(p)), c->consent(p)) Then changed = 1
    y += Ui_S(44)
    ' connection test (a very short request)
    Dim As Long tw = Ui_S(260)
    Dim As String why = Ai_Ready()
    If aiTesting Then
        Dim As Long st = Ai_Poll(gAiJob)
        gUi.anim = 1
        If st <> AI_RUNNING Then
            aiTesting = 0
            If st = AI_DONE Then
                aiTestResult = Utf8_Encode(&h2714) & " " & TrF("ai.test.ok", Left(gAiJob.text, 120)): aiTestKind = 1
            Else
                aiTestResult = Utf8_Encode(&h2716) & " " & Tr(gAiJob.errKey) & IIf(gAiJob.detail <> "", " (" & gAiJob.detail & ")", ""): aiTestKind = 2
                Log_Msg("ai test: " & gAiJob.errKey & " " & gAiJob.detail)
            End If
        End If
    End If
    If Ui_Button("ai.test", Ui_MirX(ix, tw, ix, iw), y, tw, Ui_S(38), IIf(aiTesting, Tr("ai.testing"), Tr("ai.test")), BTN_NORMAL, IIf(why = "" AndAlso aiTesting = 0, 1, 0), Tr("tip.aitest")) Then
        If Ai_Start(gAiJob, gSet.ai, AiSecret(), "Reply with one short sentence.", "Say hello to a chess learner in at most ten words.") Then aiTesting = 1: aiTestResult = ""
    End If
    y += Ui_S(46)
    If why <> "" AndAlso c->enabled Then y += Ui_TextBlock(ix, y, iw, Tr(why), FS_SMALL, gTheme.warn) + Ui_S(6)
    If aiTestResult <> "" Then y += Ui_TextBlock(ix, y, iw, aiTestResult, FS_SMALL, IIf(aiTestKind = 1, gTheme.good, gTheme.danger)) + Ui_S(6)
    y += Ui_TextBlock(ix, y, iw, Tr("ai.costnote"), FS_SMALL, gTheme.textDim) + Ui_S(8)
    contentH = y + off - py + Ui_S(10)
    Ui_ScrollEnd()
    If changed Then App_SaveSettings()
    Dim As Long bw = Ui_S(200)
    If Ui_Button("ai.back", Ui_MirX(ix + iw - bw, bw, ix, iw), btnY, bw, bh, Tr("dlg.back"), BTN_PRIMARY) OrElse Ui_KeyPressed(KEY_ESC) Then
        aiKeyInput = ""
        App_SaveSettings()
        App_Go(SCR_SETTINGS)
    End If
End Sub

' ---------------- ask dialog ----------------

Sub AiAsk_Open(ByRef ctx As AiContext)
    aiCtx = ctx
    aiAskOpen = 1
    aiAskPreset = IIf(ctx.playedMove <> "", 1, 0)
    aiAskFree = "": aiAnswer = "": aiAskErr = "": aiAskSent = 0
End Sub

Private Function PresetQuestion(ByVal k As Long) As String
    ' the question is always sent in English; the answer language is set in the system prompt
    Select Case k
    Case 0: Return "What are the main ideas and plans for both sides in this position?"
    Case 1: Return "Explain the move to discuss: is it good or bad, and why? Use the engine's best line."
    Case 2: Return "What should the side to move plan for the next few moves?"
    End Select
    Return ""
End Function

' Draws the dialog when open. Returns 1 while it is open.
Function AiAsk_Frame() As Long
    If aiAskOpen = 0 Then Return 0
    Dim As Long bh = Ui_S(40)
    Dim As URect r = Ui_DialogBegin(Ui_S(760), Ui_S(600), Tr("ai.ask.title"))
    Dim As Long y = r.y
    Dim As String why = Ai_Ready()
    If why <> "" Then
        y += Ui_TextBlock(r.x, y, r.w, Tr(why), FS_BODY, gTheme.warn) + Ui_S(12)
        Dim As Long bw = (r.w - Ui_S(12)) \ 2
        If Ui_Button("ai.ask.settings", Ui_MirX(r.x, bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("ai.opensettings"), BTN_PRIMARY) Then aiAskOpen = 0: App_Go(SCR_AISET)
        If Ui_Button("ai.ask.close0", Ui_MirX(r.x + bw + Ui_S(12), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("dlg.close")) OrElse Ui_KeyPressed(KEY_ESC) Then aiAskOpen = 0
        Return 1
    End If
    Dim As Long st = IIf(aiAskSent, Ai_Poll(gAiJob), AI_IDLE)
    If st = AI_RUNNING Then gUi.anim = 1
    If aiAskSent AndAlso st <> AI_RUNNING AndAlso aiAnswer = "" AndAlso aiAskErr = "" Then
        If st = AI_DONE Then
            aiAnswer = gAiJob.text
        Else
            aiAskErr = Tr(IIf(gAiJob.errKey <> "", gAiJob.errKey, "ai.err.connect"))
            If gAiJob.detail <> "" Then Log_Msg("ai: " & gAiJob.errKey & " " & gAiJob.detail)
        End If
    End If
    ' question
    Dim As String opts = Tr("ai.q.ideas") & "|" & IIf(aiCtx.playedMove <> "", Tr("ai.q.move") & "|", "") & Tr("ai.q.plan") & "|" & Tr("ai.q.own")
    Dim As Long nOpt = IIf(aiCtx.playedMove <> "", 4, 3)
    Dim As Long sel = aiAskPreset
    ' map the visible index to the preset numbers (0 ideas, 1 move, 2 plan, 3 own)
    If aiCtx.playedMove = "" AndAlso sel >= 1 Then sel -= 1
    Ui_Choice("ai.q", r.x, y, r.w, Ui_S(38), Tr("ai.question"), opts, sel)
    aiAskPreset = IIf(aiCtx.playedMove = "" AndAlso sel >= 1, sel + 1, sel)
    y += Ui_S(46)
    If aiAskPreset = 3 Then
        Ui_TextField("ai.q.free", r.x, y, r.w, Ui_S(38), aiAskFree, Tr("ai.q.ownhint"), 0, 300)
        y += Ui_S(46)
    End If
    y += Ui_TextBlock(r.x, y, r.w, TrF("ai.ask.sends", AiProvName(gSet.ai.provider)) & !"\n" & Bidi_Iso(AiT_Disclosure(aiCtx)), FS_SMALL, gTheme.textDim) + Ui_S(8)
    ' answer area
    Dim As Long ansTop = y, ansH = r.y + r.h - bh - Ui_S(16) - y
    Static As Long ansContent
    Dim As Long off = Ui_ScrollBegin("ai.answer", r.x - 4, ansTop, r.w + 8, ansH, ansContent)
    Dim As Long ay = ansTop - off
    If st = AI_RUNNING Then
        ay += Ui_TextBlock(r.x, ay, r.w, TrF("ai.ask.waiting", AiProvName(gSet.ai.provider), Bidi_Iso(Str(CLng(Timer - gAiJob.startedAt)))), FS_BODY, gTheme.accent) + Ui_S(6)
    ElseIf aiAnswer <> "" Then
        ay += Ui_TextBlock(r.x, ay, r.w, aiAnswer, FS_BODY, gTheme.text) + Ui_S(10)
        ay += Ui_TextBlock(r.x, ay, r.w, Tr("ai.ask.disclaimer"), FS_SMALL, gTheme.textDim) + Ui_S(6)
    ElseIf aiAskErr <> "" Then
        ay += Ui_TextBlock(r.x, ay, r.w, Utf8_Encode(&h2716) & " " & aiAskErr, FS_BODY, gTheme.danger) + Ui_S(6)
    End If
    ansContent = ay + off - ansTop
    Ui_ScrollEnd()
    Dim As Long bw = (r.w - Ui_S(24)) \ 3
    Dim As Long canSend = IIf(st <> AI_RUNNING AndAlso gAiJob.threadAlive = 0 AndAlso (aiAskPreset <> 3 OrElse Trim(aiAskFree) <> ""), 1, 0)
    If Ui_Button("ai.ask.send", Ui_MirX(r.x, bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("ai.ask.send"), BTN_PRIMARY, canSend) Then
        aiAskQuestion = IIf(aiAskPreset = 3, Trim(aiAskFree), PresetQuestion(aiAskPreset))
        aiAnswer = "": aiAskErr = ""
        Dim As Long lang = IIf(gSet.lang = LANG_HE, 1, 0)
        If Ai_Start(gAiJob, gSet.ai, AiSecret(), AiT_System(lang), AiT_User(aiCtx, aiAskQuestion)) Then aiAskSent = 1 Else aiAskErr = Tr("ai.err.busy")
    End If
    If Ui_Button("ai.ask.cancel", Ui_MirX(r.x + bw + Ui_S(12), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("ai.ask.stop"), BTN_NORMAL, IIf(st = AI_RUNNING, 1, 0)) Then
        Ai_Cancel(gAiJob)
        aiAskErr = Tr("ai.err.cancelled")
    End If
    If Ui_Button("ai.ask.close", Ui_MirX(r.x + 2 * (bw + Ui_S(12)), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("dlg.close")) OrElse Ui_KeyPressed(KEY_ESC) Then
        If st = AI_RUNNING Then Ai_Cancel(gAiJob)
        aiAskOpen = 0
    End If
    Return 1
End Function
