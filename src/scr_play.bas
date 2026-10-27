' scr_play.bas - game screen: two players on one computer, and the analysis board
' (included by chessteacher.bas)

Type MvTok
    txt As String
    node As Long
    kind As Long        ' 0 = move number, 1 = move, 2 = bracket, 3 = comment word
    depth As Long
    x As Long
    y As Long
    w As Long
End Type

Declare Sub Setup_FromPos(ByRef p As ChPos)
Declare Sub Lesson_Open(ByVal li As Long, ByVal fromStep As Long)
' 1 while the analysis board explores a famous game (shows "back to the game")
Dim Shared As Long famReturn
Declare Sub Tourney_Show(ByRef tid As String)
Declare Sub Tourney_GameFinished(ByRef tid As String, ByVal gi As Long, ByRef result As String, ByRef file As String)
Declare Sub Report_Open(ByRef g As ChGame, ByVal playerSide As Long, ByRef archiveFile As String)

Dim Shared As MvTok mvToks(Any)
Dim Shared As Long mvTokN
Dim Shared As String loadNames(Any), loadTitles(Any)
Dim Shared As Long loadN

Private Sub Tok_Add(ByRef t As String, ByVal node As Long, ByVal kind As Long, ByVal depth As Long)
    If mvTokN > UBound(mvToks) Then ReDim Preserve mvToks(0 To mvTokN * 2 + 64)
    mvToks(mvTokN).txt = t
    mvToks(mvTokN).node = node
    mvToks(mvTokN).kind = kind
    mvToks(mvTokN).depth = depth
    mvTokN += 1
End Sub

Private Sub Tok_Line(ByRef g As ChGame, ByVal n As Long, ByVal isVarStart As Long, ByVal depth As Long)
    Dim As Long needNum = 1, first = 1
    While n >= 0
        Dim As ChPos Ptr pp = @g.nodes(g.nodes(n).parent).pos
        If pp->side = CLR_WHITE Then
            Tok_Add(pp->fullmove & ".", n, 0, depth)
        ElseIf needNum Then
            Tok_Add(pp->fullmove & "...", n, 0, depth)
        End If
        Dim As String mvTxt = San_Show(g.nodes(n).san)
        Dim As String ng = g.nodes(n).nags
        If ng <> "" Then
            Dim As Long nv = ValInt(Mid(ng, 2))
            mvTxt &= Nag_ToSymbol(nv)
        End If
        Tok_Add(mvTxt, n, 1, depth)
        needNum = 0
        If g.nodes(n).comment <> "" Then
            ' comments: split into words so they wrap
            Dim As String cm = g.nodes(n).comment & " "
            Dim As Long a = 1
            While a <= Len(cm)
                Dim As Long b = InStr(a, cm, " ")
                If b > a Then Tok_Add(Mid(cm, a, b - a), n, 3, depth)
                a = b + 1
            Wend
            needNum = 1
        End If
        If Not (first <> 0 AndAlso isVarStart <> 0) Then
            Dim As Long sib = g.nodes(n).nextSibling
            While sib >= 0
                Tok_Add("(", sib, 2, depth + 1)
                Tok_Line(g, sib, 1, depth + 1)
                Tok_Add(")", sib, 2, depth + 1)
                needNum = 1
                sib = g.nodes(sib).nextSibling
            Wend
        End If
        first = 0
        n = g.nodes(n).firstChild
    Wend
End Sub

Function Play_Clock() As Boolean
    Return gPlay.clock.enabled <> 0
End Function

' games with a result (two players, against the computer) as opposed to the analysis board
Function Play_IsGame() As Boolean
    Return gPlay.mode <> PM_ANALYSIS
End Function

Function Play_EngineSide() As Long
    Return 1 - gPlay.humanSide
End Function

Sub Play_StartNew(ByVal mode As Long, ByRef fen As String)
    Game_Init(gPlay.g, fen)
    Bv_Init(gPlay.bv)
    gPlay.mode = mode
    gPlay.names(0) = "": gPlay.names(1) = ""
    If mode <> PM_ANALYSIS Then
        Clock_Setup(gPlay.clock, gSet.clockBaseMin * 60000, gSet.clockIncSec * 1000)
    Else
        Clock_Setup(gPlay.clock, 0, 0)
    End If
    gPlay.engPhase = 0: gPlay.engSearching = 0: gPlay.engMove = ""
    gPlay.anaSearching = 0: gPlay.anaConfigured = 0
    If gPlay.rng = 0 Then gPlay.rng = CULng(Timer * 1000) Or 1
    If Eng_IsThinking(gEng) Then Eng_Stop(gEng)
    Tutor_Reset()
    famReturn = 0
    gPlay.profile = "": gPlay.style = 0: gPlay.tourId = "": gPlay.tourGame = -1
    gPlay.assist = gSet.assist
    If mode = PM_ENGINE Then
        gPlay.level = gSet.oppLevel
        If gSet.oppColor = 2 Then
            gPlay.rng = gPlay.rng * 1664525 + 1013904223
            gPlay.humanSide = IIf((gPlay.rng Shr 16) And 1, CLR_WHITE, CLR_BLACK)
        Else
            gPlay.humanSide = gSet.oppColor
        End If
        gPlay.bv.flipped = IIf(gPlay.humanSide = CLR_BLACK, 1, 0)
        gPlay.names(gPlay.humanSide) = gSet.playerName
        gPlay.names(1 - gPlay.humanSide) = TrF("play.computername", Str(gPlay.level))
        EngMgr_Ensure()
    End If
    gPlay.dlg = DLG_NONE
    gPlay.overShown = 0
    gPlay.active = 1
    gPlay.followCur = 1
    Game_SetTag(gPlay.g, "Event", IIf(mode = PM_LOCAL, "Chess Teacher: two players", IIf(mode = PM_ENGINE, "Chess Teacher: training game", "Chess Teacher: analysis")))
    Game_SetTag(gPlay.g, "Site", "Chess Teacher")
    Dim As String d = Date   ' mm-dd-yyyy
    Game_SetTag(gPlay.g, "Date", Mid(d, 7, 4) & "." & Left(d, 2) & "." & Mid(d, 4, 2))
    Ui_ScrollTo("play.moves", 0)
    Play_Autosave()
End Sub

Function Play_Resume() As Boolean
    Dim As String c
    If Store_ReadChecked(Autosave_Path(), c) < 0 Then Return False
    Dim As String e
    If Not Play_Deserialize(gPlay, c, e) Then
        Log_Msg("autosave not loadable: " & e)
        Return False
    End If
    Return True
End Function

Private Function Play_AtLiveEnd() As Boolean
    Return gPlay.g.cur = Game_MainlineEnd(gPlay.g)
End Function

Private Sub Play_SyncLastMove()
    Dim As Long c = gPlay.g.cur
    If c > 0 Then
        Bv_SetLastMove(gPlay.bv, gPlay.g.nodes(c).mv.from, gPlay.g.nodes(c).mv.dest)
    Else
        Bv_SetLastMove(gPlay.bv, -1, -1)
    End If
    gPlay.bv.sel = -1
    gPlay.followCur = 1
End Sub

Private Sub Play_MoveSound(ByRef m As ChMove, ByRef after As ChPos)
    If Pos_InCheck(after) Then
        Audio_Play(SND_CHECK)
    ElseIf m.promo <> 0 Then
        Audio_Play(SND_PROMOTE)
    ElseIf m.flags And MF_CASTLE Then
        Audio_Play(SND_CASTLE)
    ElseIf m.flags And MF_CAPTURE Then
        Audio_Play(SND_CAPTURE)
    Else
        Audio_Play(SND_MOVE)
    End If
End Sub

Private Sub Play_DoMove(ByRef m As ChMove, ByVal animate As Long)
    Dim As Long mover = Game_Pos(gPlay.g)->side
    Dim As Long n
    If gPlay.mode = PM_ANALYSIS Then
        n = Game_AddMove(gPlay.g, m)
    Else
        n = Game_AddMoveMain(gPlay.g, m)
    End If
    If n < 0 Then Audio_Play(SND_ILLEGAL): Exit Sub
    If animate AndAlso gSet.animate Then Bv_Animate(gPlay.bv, gPlay.g.nodes(n).mv, gNow)
    Play_SyncLastMove()
    Play_MoveSound(gPlay.g.nodes(n).mv, gPlay.g.nodes(n).pos)
    If Play_IsGame() Then
        If gPlay.clock.enabled Then
            If gPlay.clock.running < 0 Then
                ' the clocks start with the first move
                Clock_Start(gPlay.clock, 1 - mover, gNow)
            Else
                Clock_MoveMade(gPlay.clock, mover, gNow)
            End If
            gPlay.g.nodes(n).clockMs = CLng(gPlay.clock.remain(mover))
        End If
        If Game_CheckAutoEnd(gPlay.g) <> TERM_NONE Then
            Clock_Stop(gPlay.clock, gNow)
            Audio_Play(SND_GAMEEND)
        End If
    End If
    Play_Autosave()
End Sub

Private Sub Play_Takeback()
    If Not Play_IsGame() OrElse Game_MainlineEnd(gPlay.g) = 0 Then Exit Sub
    ' no takebacks under tournament conditions
    If gPlay.mode = PM_ENGINE AndAlso gPlay.assist = ASSIST_TOURNAMENT Then Ui_Toast(Tr("assist.notakeback")): Exit Sub
    If gPlay.tutPhase <> TP_IDLE AndAlso Eng_IsThinking(gEng) Then Eng_Stop(gEng)
    gPlay.tutPhase = TP_IDLE
    Game_GoTo(gPlay.g, Game_MainlineEnd(gPlay.g))
    Dim As Long removed = 0
    Do
        Dim As Long p = gPlay.g.nodes(gPlay.g.cur).parent
        If p < 0 Then Exit Do
        Game_TruncateAfter(gPlay.g, p)
        Game_GoTo(gPlay.g, p)
        removed += 1
        ' against the computer: go back to the player's own move
        If gPlay.mode <> PM_ENGINE OrElse Game_Pos(gPlay.g)->side = gPlay.humanSide Then Exit Do
    Loop
    If gPlay.mode = PM_ENGINE Then
        If gPlay.engSearching Then Eng_Stop(gEng)
        gPlay.engSearching = 0: gPlay.engMove = ""
    End If
    If gPlay.g.term <> TERM_NONE Then Game_SetResult(gPlay.g, TERM_NONE, -1): gPlay.overShown = 0
    If gPlay.clock.enabled AndAlso gPlay.clock.flagged < 0 AndAlso gPlay.g.cur > 0 Then
        Clock_Stop(gPlay.clock, gNow)
        Clock_Start(gPlay.clock, Game_Pos(gPlay.g)->side, gNow)
    End If
    Play_SyncLastMove()
    Play_Autosave()
    Ui_Toast(Tr("play.tookback"))
End Sub

' ---- the computer's turn ----

Private Sub Play_EngineTurn()
    Dim As ChGame Ptr g = @gPlay.g
    If g->term <> TERM_NONE Then
        If CBool(gPlay.engSearching <> 0) AndAlso Eng_IsThinking(gEng) Then Eng_Stop(gEng)
        gPlay.engSearching = 0: gPlay.engMove = ""
        Exit Sub
    End If
    Dim As Long endNode = Game_MainlineEnd(*g)
    If g->nodes(endNode).pos.side <> Play_EngineSide() Then
        gPlay.engSearching = 0: gPlay.engMove = ""
        Exit Sub
    End If
    If Not EngMgr_Ensure() Then Exit Sub
    If gEng.state = ENG_READY AndAlso gPlay.engPhase = 0 Then
        Opp_Configure(gEng, gPlay.level)
        Eng_NewGame(gEng)
        gPlay.engPhase = 1
        gPlay.anaConfigured = 0
    End If
    ' a profile's favourite first move (checked by the rules)
    If gPlay.engMove = "" AndAlso gPlay.engSearching = 0 AndAlso gPlay.profile <> "" AndAlso Game_Ply(*g, endNode) < 2 Then
        Dim As Long pfi = Prof_Find(gPlay.profile)
        If pfi >= 0 Then
            Dim As String bm = Prof_BookMove(*Prof_Get(pfi), Game_MainlineUCI(*g, endNode))
            Dim As ChMove bmm
            If bm <> "" AndAlso Mv_FromUCI(g->nodes(endNode).pos, bm, bmm) Then
                gPlay.engMove = bm
                gPlay.engMoveAt = gNow + 0.6
            End If
        End If
    End If
    If gPlay.engMove = "" AndAlso gPlay.engSearching = 0 AndAlso gEng.state = ENG_READY AndAlso gPlay.engPhase = 1 Then
        Dim As OppLevel lv
        Opp_GetLevel(gPlay.level, gEng, lv)
        Dim As Long ok
        If lv.mode = LVM_FULL AndAlso gPlay.clock.enabled Then
            ok = Eng_GoClock(gEng, Game_StartFEN(*g), Game_MainlineUCI(*g, endNode), gPlay.clock.remain(0), gPlay.clock.remain(1), gPlay.clock.incMs, gPlay.clock.incMs)
        Else
            ok = Opp_StartSearch(gEng, gPlay.level, Game_StartFEN(*g), Game_MainlineUCI(*g, endNode), gSet.engineMoveMs)
        End If
        If ok Then
            gPlay.engSearching = 1
            gPlay.engNode = endNode
            gPlay.engStartAt = gNow
        End If
    End If
    If gPlay.engSearching AndAlso gEng.searchDone AndAlso gEng.state = ENG_READY Then
        gPlay.engSearching = 0
        If gPlay.engNode = endNode Then
            Dim As String mv = Opp_ChooseMove(gEng, gPlay.level, gPlay.rng, gPlay.style, @g->nodes(endNode).pos)
            Dim As ChMove m
            ' the rules decide: an illegal engine move is never played
            If Not Mv_FromUCI(g->nodes(endNode).pos, mv, m) Then mv = gEng.bestmove
            If Not Mv_FromUCI(g->nodes(endNode).pos, mv, m) Then
                Log_Msg("engine move rejected: '" & gEng.bestmove & "' in " & Pos_ToFEN(g->nodes(endNode).pos))
                Ui_Toast(Tr("eng.err.illegal"), TOAST_BAD)
                If gEngKind = EKIND_EXTERNAL Then
                    gEngNotice = TrF("eng.fallback", Tr("eng.err.illegal"))
                    Eng_Quit(gEng)
                    gEng.state = ENG_FAILED
                    EngMgr_Ensure()
                    gPlay.engPhase = 0
                End If
            Else
                gPlay.engMove = mv
                ' weaker levels "think" a moment, so their moves do not appear instantly
                gPlay.engMoveAt = gPlay.engStartAt + IIf(gPlay.level <= 5, 0.8, 0.35)
            End If
        End If
    End If
    If gPlay.engMove <> "" AndAlso gNow >= gPlay.engMoveAt Then
        Dim As ChMove m
        Game_GoTo(*g, endNode)
        ' the computer claims a draw when the rules allow it and it is not better
        If (Game_CanClaimRep3(*g) OrElse Game_CanClaimFifty(*g)) AndAlso Opp_EvalForMover(gEng) <= 0 Then
            Game_ClaimDraw(*g)
            Clock_Stop(gPlay.clock, gNow)
            Audio_Play(SND_GAMEEND)
            Play_Autosave()
        ElseIf Mv_FromUCI(g->nodes(endNode).pos, gPlay.engMove, m) Then
            Play_DoMove(m, 1)
        End If
        gPlay.engMove = ""
    End If
End Sub

' ---- engine analysis on the analysis board ----

Private Sub Play_AnalysisTick()
    If gPlay.mode <> PM_ANALYSIS OrElse gPlay.anaOn = 0 Then
        If CBool(gPlay.anaSearching <> 0) AndAlso Eng_IsThinking(gEng) Then Eng_Stop(gEng)
        gPlay.anaSearching = 0
        Exit Sub
    End If
    If Not EngMgr_Ensure() Then Exit Sub
    If gPlay.anaSearching Then
        If gPlay.anaNode <> gPlay.g.cur AndAlso Eng_IsThinking(gEng) Then Eng_Stop(gEng)
        If gEng.state <> ENG_THINKING Then gPlay.anaSearching = 0
    End If
    If gPlay.anaSearching = 0 AndAlso gEng.state = ENG_READY Then
        If gPlay.anaConfigured = 0 Then
            Eng_SetOption(gEng, "UCI_LimitStrength", "false")
            Eng_SetOption(gEng, "MultiPV", Str(gSet.anaLines))
            gPlay.anaConfigured = 1
            gPlay.engPhase = 0        ' a computer game must reconfigure the engine
        End If
        ' no search in finished positions
        Dim As ChPos Ptr p = Game_Pos(gPlay.g)
        If Pos_HasLegalMove(*p) Then
            If Eng_Go(gEng, Game_StartFEN(gPlay.g), Game_MainlineUCI(gPlay.g, gPlay.g.cur), LIM_INFINITE, 0) Then
                gPlay.anaSearching = 1
                gPlay.anaNode = gPlay.g.cur
            End If
        End If
    End If
End Sub

Private Function Play_AnalysisPanel(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal maxH As Long) As Long
    Dim As Long rowH = Ui_S(26)
    Dim As Long nl = gSet.anaLines
    Dim As Long h = Ui_S(30) + nl * rowH + Ui_S(8)
    If h > maxH Then h = maxH
    Cv_FillRoundRect(gCv, x, y, w, h, Ui_S(8), gTheme.panelAlt)
    Dim As String head
    If gEng.state = ENG_STARTING Then
        head = Tr("eng.starting")
    ElseIf gEng.state = ENG_FAILED Then
        head = Tr(gEng.errKey)
    Else
        Dim As Long d = IIf(gEng.lines(1).valid, gEng.lines(1).depth, 0)
        head = EngMgr_Name() & "  " & Utf8_Encode(&h00B7) & "  " & TrF("eng.depth", Str(d)) & "  " & Utf8_Encode(&h00B7) & "  " & Tr("eng.whitepov")
    End If
    Ui_Label(x + Ui_S(10), y + Ui_S(3), w - Ui_S(20), Ui_S(26), head, FS_SMALL, gTheme.textDim)
    Dim As Long fs = Ui_FS(FS_SMALL)
    Dim As Long fresh = IIf(gPlay.anaSearching AndAlso gPlay.anaNode = gPlay.g.cur, 1, 0)
    For i As Long = 1 To nl
        Dim As Long ry = y + Ui_S(28) + (i - 1) * rowH
        If ry + rowH > y + h Then Exit For
        If fresh = 0 OrElse gEng.lines(i).valid = 0 Then Continue For
        Dim As String sc = Eng_ScoreText(gEng.lines(i), gEng.searchSide)
        Dim As Long sw = Ui_S(64)
        ' scores and moves are left-to-right in both languages
        Cv_FillRoundRect(gCv, x + Ui_S(10), ry + Ui_S(2), sw, rowH - Ui_S(5), Ui_S(4), IIf(Left(sc, 1) = "-" OrElse Left(sc, 2) = "#-", &hFF2A2A2A, &hFFF4F4F0))
        Txt_DrawBox(gCv, x + Ui_S(10), ry + Ui_S(2), sw, rowH - Ui_S(5), sc, FACE_BOLD, fs, IIf(Left(sc, 1) = "-" OrElse Left(sc, 2) = "#-", &hFFF4F4F0, &hFF202020), ALIGN_CENTER, 0)
        Dim As String pvs = Eng_PvToSan(gEng.searchFen, gEng.lines(i).pv, 12)
        Txt_DrawBox(gCv, x + Ui_S(10) + sw + Ui_S(8), ry, w - sw - Ui_S(28), rowH, pvs, FACE_REGULAR, fs, gTheme.text, ALIGN_LEFT, 0)
    Next
    gUi.anim = 1
    Return h
End Function

Private Function SanitizeName(ByRef s As String) As String
    Dim As String r
    For i As Long = 0 To Len(s) - 1
        Dim As Long c = s[i]
        If (c >= 48 AndAlso c <= 57) OrElse (c >= 65 AndAlso c <= 90) OrElse (c >= 97 AndAlso c <= 122) OrElse c = 45 OrElse c = 95 Then
            r &= Chr(c)
        ElseIf c = 32 Then
            r &= "_"
        End If
    Next
    If Len(r) > 40 Then r = Left(r, 40)
    Return r
End Function

Private Function NowStamp() As String
    Dim As String d = Date, t = Time
    Return Mid(d, 7, 4) & Left(d, 2) & Mid(d, 4, 2) & "_" & Left(t, 2) & Mid(t, 4, 2) & Right(t, 2)
End Function

Private Sub Play_SaveTo(ByRef title As String)
    Dim As String base1 = SanitizeName(title)
    If base1 = "" Then base1 = "game"
    base1 = NowStamp() & "_" & base1
    Game_SetTag(gPlay.g, "CTName", IIf(title = "", base1, title))
    Dim As String p = Path_Join(Path_Join(App_DataDir(), "saves"), base1 & ".pgn")
    If Store_WriteAtomic(p, Play_Serialize(gPlay)) Then
        Ui_Toast(TrF("play.saved", p), TOAST_GOOD)
    Else
        Ui_Toast(Tr("err.save"), TOAST_BAD)
    End If
End Sub

Private Sub Play_ListSaves()
    Dim As String nm()
    loadN = Dir_List(Path_Join(App_DataDir(), "saves"), "*.pgn", nm())
    ReDim loadNames(0 To IIf(loadN > 0, loadN - 1, 0))
    ReDim loadTitles(0 To IIf(loadN > 0, loadN - 1, 0))
    ' newest first
    For i As Long = 0 To loadN - 1
        loadNames(i) = nm(loadN - 1 - i)
        Dim As String c
        File_ReadAll(Path_Join(Path_Join(App_DataDir(), "saves"), loadNames(i)), c)
        Dim As Long p = InStr(c, "[CTName """)
        If p > 0 Then
            Dim As Long q = InStr(p + 9, c, """]")
            loadTitles(i) = Mid(c, p + 9, q - p - 9)
        Else
            loadTitles(i) = loadNames(i)
        End If
    Next
    gPlay.loadSel = IIf(loadN > 0, 0, -1)
End Sub

Private Sub Play_LoadText(ByRef txt As String, ByVal asAnalysis As Long)
    Dim As String t = Trim(txt, Any !" \r\n\t")
    If t = "" Then Ui_Toast(Tr("err.clipboard.empty"), TOAST_BAD): Exit Sub
    ' a single line that is a valid FEN?
    If InStr(t, !"\n") = 0 AndAlso InStr(t, "/") > 0 Then
        Dim As ChPos tp
        Dim As String ek
        If Pos_FromFEN(tp, t, ek) Then
            Play_StartNew(IIf(asAnalysis, PM_ANALYSIS, gPlay.mode), t)
            Ui_Toast(Tr("play.fenloaded"), TOAST_GOOD)
            Exit Sub
        ElseIf InStr(t, "[") = 0 AndAlso InStr(t, "1.") = 0 Then
            Ui_Toast(Tr("err.fen") & " " & Tr(ek), TOAST_BAD)
            Exit Sub
        End If
    End If
    Dim As String chunks()
    Dim As Long n = Pgn_Split(t, chunks())
    If n < 1 Then Ui_Toast(Tr("err.pgn"), TOAST_BAD): Exit Sub
    Dim As String e
    Dim As PlayState Ptr ps = @gPlay
    If Not Play_Deserialize(*ps, chunks(0), e) Then
        Ui_Toast(Tr("err.pgn") & " " & e, TOAST_BAD)
        Exit Sub
    End If
    If asAnalysis Then gPlay.mode = PM_ANALYSIS
    Game_GoStart(gPlay.g)
    Play_SyncLastMove()
    Play_Autosave()
    Ui_Toast(IIf(n > 1, TrF("play.pgnloadedfirst", Str(n)), Tr("play.pgnloaded")), TOAST_GOOD)
End Sub

' ---- drawing helpers ----

Private Sub Play_PlayerCard(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByVal side As Long)
    Dim As ChPos Ptr p = Game_Pos(gPlay.g)
    Dim As Long toMove = IIf(p->side = side AndAlso gPlay.g.term = TERM_NONE, 1, 0)
    Cv_FillRoundRect(gCv, x, y, w, h, Ui_S(8), IIf(toMove, Col_Mix(gTheme.panelAlt, gTheme.accent, 0.12), gTheme.panelAlt))
    If toMove Then Cv_RoundRectOutline(gCv, x, y, w, h, Ui_S(8), Ui_S(2.5), gTheme.accent)
    Dim As Long pad = Ui_S(12)
    ' piece icon for the colour
    Dim As Long isz = h - Ui_S(14)
    Dim As Long ix = Ui_MirX(x + pad, isz, x, w)
    Piece_Draw(gCv, MakePiece(side, PC_KING), ix, y + (h - isz) \ 2, isz)
    Dim As String nm = gPlay.names(side)
    If nm = "" Then nm = Side_Name(side)
    Dim As Long tx = x + pad + isz + Ui_S(10)
    Dim As Long tw = w - (tx - x) - pad
    ' clock on the end side
    Dim As Long clkW = 0
    If gPlay.clock.enabled Then
        Dim As String ct = Clock_Format(gPlay.clock.remain(side))
        clkW = Txt_Width("00:00.0", FACE_MONO, Ui_FS(FS_LARGE)) + Ui_S(20)
        Dim As Long cx = Ui_MirX(x + w - pad - clkW, clkW, x, w)
        Dim As Long running = IIf(gPlay.clock.running = side, 1, 0)
        Dim As ULong cbg = IIf(running, gTheme.accent, gTheme.inputBg)
        Dim As ULong cfg = IIf(running, gTheme.accentText, gTheme.text)
        If gPlay.clock.remain(side) < 10000 Then cfg = IIf(running, gTheme.accentText, gTheme.danger): If running Then cbg = gTheme.danger
        Cv_FillRoundRect(gCv, cx, y + Ui_S(8), clkW, h - Ui_S(16), Ui_S(6), cbg)
        Txt_DrawBox(gCv, cx, y + Ui_S(8), clkW, h - Ui_S(16), ct, FACE_MONO, Ui_FS(FS_LARGE), cfg, ALIGN_CENTER, 0)
        tw -= clkW + Ui_S(8)
    End If
    Ui_Label(Ui_MirX(tx, tw, x, w), y + Ui_S(4), tw, h \ 2, nm, FS_BODY, gTheme.text, ALIGN_START, FACE_BOLD)
    ' second line: "to move" marker (text + dot, not colour alone) and material balance
    Dim As String info
    If toMove Then info = Utf8_Encode(&h25CF) & " " & Tr("play.tomove")
    Dim As Long diff = Pos_Material(*p, side) - Pos_Material(*p, 1 - side)
    If diff > 0 Then info &= IIf(info <> "", "   ", "") & TrF("play.material", Bidi_Iso("+" & diff))
    Ui_Label(Ui_MirX(tx, tw, x, w), y + h \ 2 - Ui_S(2), tw, h \ 2, info, FS_SMALL, IIf(toMove, gTheme.accent, gTheme.textDim))
End Sub

Private Function Play_StatusText() As String
    Dim As ChPos Ptr p = Game_Pos(gPlay.g)
    If CBool(gPlay.g.term <> TERM_NONE) AndAlso Play_IsGame() AndAlso Play_AtLiveEnd() Then Return Result_Text(gPlay.g)
    If Play_IsGame() AndAlso Not Play_AtLiveEnd() Then Return Tr("play.viewing")
    If CBool(gPlay.mode = PM_ENGINE AndAlso p->side = Play_EngineSide()) AndAlso Pos_HasLegalMove(*p) Then
        If gEng.state = ENG_STARTING Then Return Tr("eng.starting")
        If gEng.state = ENG_FAILED Then Return Tr(gEng.errKey)
        Dim As String dots = Left("...", (Int(gNow * 3) Mod 3) + 1)
        If Tutor_Busy() Then Return Tr("tut.checking") & dots
        Return Tr("play.thinking") & dots
    End If
    Select Case Pos_Status(*p)
    Case ST_CHECKMATE: Return Tr("term.checkmate") & " " & Utf8_Encode(&h2014) & " " & IIf(p->side = CLR_WHITE, Tr("result.blackwins"), Tr("result.whitewins"))
    Case ST_STALEMATE: Return Tr("term.stalemate")
    Case ST_DEAD: Return Tr("term.dead")
    End Select
    Dim As String s
    If Pos_InCheck(*p) Then
        s = TrF("play.incheck", Side_Name(p->side))
    Else
        s = TrF("play.sidetomove", Side_Name(p->side))
    End If
    If Play_IsGame() Then
        If Game_CanClaimRep3(gPlay.g) Then s &= "  " & Tr("play.canclaim3")
        If Game_CanClaimFifty(gPlay.g) Then s &= "  " & Tr("play.canclaim50")
    End If
    Return s
End Function

Private Sub Play_MoveList(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long)
    Cv_FillRoundRect(gCv, x, y, w, h, Ui_S(8), gTheme.inputBg)
    Cv_RoundRectOutline(gCv, x, y, w, h, Ui_S(8), 1, gTheme.border)
    mvTokN = 0
    If gPlay.g.nodes(0).comment <> "" Then
        Dim As String cm = gPlay.g.nodes(0).comment & " "
        Dim As Long a = 1
        While a <= Len(cm)
            Dim As Long b = InStr(a, cm, " ")
            If b > a Then Tok_Add(Mid(cm, a, b - a), 0, 3, 0)
            a = b + 1
        Wend
    End If
    If gPlay.g.nodes(0).firstChild >= 0 Then Tok_Line(gPlay.g, gPlay.g.nodes(0).firstChild, 0, 0)
    ' layout (notation is always left-to-right)
    Dim As Long fs = Ui_FS(FS_BODY), fsv = Ui_FS(FS_SMALL)
    Dim As Long lh = Txt_LineHeight(FACE_REGULAR, fs) + Ui_S(4)
    Dim As Long pad = Ui_S(10), cx = 0, cy = 0, iw = w - 2 * pad - Ui_S(10)
    Dim As Long curTokY = -1
    For i As Long = 0 To mvTokN - 1
        With mvToks(i)
            Dim As Long tfs = IIf(.depth > 0 OrElse .kind = 3, fsv, fs)
            .w = Txt_Width(.txt, IIf(.kind = 1 AndAlso .depth = 0, FACE_BOLD, FACE_REGULAR), tfs) + Ui_S(6)
            ' start a new row before a main-line move number, if the row is getting full
            If cx > 0 AndAlso cx + .w > iw Then cx = 0: cy += lh
            .x = cx: .y = cy
            cx += .w + IIf(.kind = 2 AndAlso .txt = "(", 0, Ui_S(2))
            If .kind = 1 AndAlso .node = gPlay.g.cur Then curTokY = cy
        End With
    Next
    Dim As Long contentH = cy + lh + pad
    If gPlay.followCur AndAlso curTokY >= 0 Then
        Dim As Long so = Ui_ScrollGet("play.moves")
        If curTokY < so Then Ui_ScrollTo("play.moves", curTokY)
        If curTokY + lh > so + h - 2 * pad Then Ui_ScrollTo("play.moves", curTokY + lh - h + 2 * pad)
        gPlay.followCur = 0
    End If
    Dim As Long off = Ui_ScrollBegin("play.moves", x, y + Ui_S(2), w, h - Ui_S(4), contentH)
    For i As Long = 0 To mvTokN - 1
        With mvToks(i)
            Dim As Long tx = x + pad + .x, ty = y + pad + .y - off
            If ty + lh < y OrElse ty > y + h Then Continue For
            Dim As Long tfs = IIf(.depth > 0 OrElse .kind = 3, fsv, fs)
            Dim As ULong col = gTheme.text
            If .kind = 0 Then col = gTheme.textDim
            If .depth > 0 Then col = Col_Mix(gTheme.text, gTheme.inputBg, 0.3)
            If .kind = 3 Then col = gTheme.good
            If .kind = 1 Then
                Dim As Long hov = IIf(Ui_Hover(tx - 2, ty, .w, lh), 1, 0)
                If .node = gPlay.g.cur Then
                    Cv_FillRoundRect(gCv, tx - Ui_S(3), ty, .w, lh - Ui_S(2), Ui_S(4), gTheme.accent)
                    col = gTheme.accentText
                ElseIf hov Then
                    Cv_FillRoundRect(gCv, tx - Ui_S(3), ty, .w, lh - Ui_S(2), Ui_S(4), gTheme.buttonHover)
                End If
                If hov Then
                    gUi.cursor = CURSOR_HAND
                    If gIn.mPressed Then Game_GoTo(gPlay.g, .node): Play_SyncLastMove(): gPlay.followCur = 0
                End If
            End If
            Txt_Draw(gCv, tx, ty + (lh - Txt_LineHeight(FACE_REGULAR, tfs)) \ 2 - Ui_S(1), .txt, IIf(.kind = 1 AndAlso .depth = 0, FACE_BOLD, FACE_REGULAR), tfs, col, 0)
        End With
    Next
    If mvTokN = 0 Then
        Ui_TextBlock(x + pad, y + pad, w - 2 * pad, Tr("play.nomoves"), FS_SMALL, gTheme.textDim)
    End If
    Ui_ScrollEnd()
End Sub

' ---- dialogs ----

Function Mode_ToIdx(ByVal mode As Long) As Long
    Select Case mode
    Case PM_ENGINE: Return 1
    Case PM_ANALYSIS: Return 2
    End Select
    Return 0
End Function

Dim Shared As Long newSuggested

Sub NewGame_Open(ByVal mode As Long)
    gPlay.newMode = Mode_ToIdx(mode)
    gPlay.newColor = gSet.oppColor
    gPlay.newLevel = gSet.oppLevel - 1
    ' adapt the level to recent results (a suggestion: the player can change it)
    newSuggested = 0
    If gSet.adaptLevel Then
        Dim As Long sl = Hist_SuggestedLevel(gSet.oppLevel)
        If sl <> gSet.oppLevel Then newSuggested = IIf(sl > gSet.oppLevel, 1, -1): gPlay.newLevel = sl - 1
    End If
    gPlay.newAssist = gSet.assist
    Dim As Long mins(0 To 6) = {0, 5, 10, 15, 25, 30, 60}
    gPlay.newClock = 0
    For i As Long = 0 To 6
        If mins(i) = gSet.clockBaseMin Then gPlay.newClock = i
    Next
End Sub

' New game options. Returns 1 when a game was started, -1 when cancelled, 0 while open.
Function NewGame_Dialog() As Long
    Dim As Long bh = Ui_S(42)
    Dim As URect r = Ui_DialogBegin(Ui_S(660), Ui_S(560), Tr("dlg.new.title"))
    Dim As Long rh = Ui_S(40), y = r.y
    Ui_Choice("dlg.new.mode", r.x, y, r.w, rh, Tr("dlg.new.mode"), Tr("dlg.new.mode.local") & "|" & Tr("dlg.new.mode.engine") & "|" & Tr("dlg.new.mode.analysis"), gPlay.newMode)
    y += rh + Ui_S(12)
    Dim As Long modeSel = IIf(gPlay.newMode = 1, PM_ENGINE, IIf(gPlay.newMode = 2, PM_ANALYSIS, PM_LOCAL))
    If modeSel = PM_ENGINE Then
        EngMgr_Ensure()
        Ui_Choice("dlg.new.color", r.x, y, r.w, rh, Tr("dlg.new.color"), Tr("side.white") & "|" & Tr("side.black") & "|" & Tr("dlg.new.random"), gPlay.newColor)
        y += rh + Ui_S(10)
        Dim As String lvls
        For i As Long = 1 To OPP_LEVELS
            lvls &= IIf(i > 1, "|", "") & TrF("opp.level", Str(i))
        Next
        Ui_Choice("dlg.new.level", r.x, y, r.w, rh, Tr("dlg.new.level"), lvls, gPlay.newLevel, Tr("tip.level"))
        y += rh + Ui_S(6)
        Dim As String dk = Opp_LevelDescKey(gPlay.newLevel + 1, gEng)
        Dim As OppLevel lv
        Opp_GetLevel(gPlay.newLevel + 1, gEng, lv)
        Dim As String desc = TrF(dk, Str(lv.elo), EngMgr_Name())
        If gEng.state = ENG_STARTING Then desc = Tr("eng.starting")
        If newSuggested <> 0 AndAlso gPlay.newLevel + 1 <> gSet.oppLevel Then desc = Tr(IIf(newSuggested > 0, "dlg.new.suggestup", "dlg.new.suggestdown")) & " " & desc
        y += Ui_TextBlock(r.x, y, r.w, desc, FS_SMALL, gTheme.textDim) + Ui_S(10)
        Ui_Choice("dlg.new.assist", r.x, y, r.w, rh, Tr("dlg.new.assist"), Tr("assist.guided") & "|" & Tr("assist.hints") & "|" & Tr("assist.independent") & "|" & Tr("assist.tournament"), gPlay.newAssist, Tr("tip.assist"))
        y += rh + Ui_S(6)
        y += Ui_TextBlock(r.x, y, r.w, Tr("assist.desc." & gPlay.newAssist), FS_SMALL, gTheme.textDim) + Ui_S(10)
    End If
    If modeSel <> PM_ANALYSIS Then
        Ui_Choice("dlg.new.clock", r.x, y, r.w, rh, Tr("dlg.new.clock"), Tr("clock.none") & "|5+3|10+5|15+10|25+10|30+0|60+0", gPlay.newClock, Tr("tip.clock"))
    End If
    Dim As Long bw = (r.w - Ui_S(12)) \ 2
    If Ui_Button("dlg.new.start", Ui_MirX(r.x, bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("dlg.new.start"), BTN_PRIMARY) OrElse Ui_KeyPressed(KEY_ENTER) Then
        Dim As Long mins(0 To 6) = {0, 5, 10, 15, 25, 30, 60}, incs(0 To 6) = {0, 3, 5, 10, 10, 0, 0}
        gSet.clockBaseMin = mins(gPlay.newClock): gSet.clockIncSec = incs(gPlay.newClock)
        If modeSel = PM_ENGINE Then
            gSet.oppColor = gPlay.newColor
            gSet.oppLevel = gPlay.newLevel + 1
            gSet.assist = gPlay.newAssist
        End If
        App_SaveSettings()
        Play_StartNew(modeSel, "")
        Return 1
    End If
    If Ui_Button("dlg.cancel", Ui_MirX(r.x + bw + Ui_S(12), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("dlg.cancel")) OrElse Ui_KeyPressed(KEY_ESC) Then Return -1
    Return 0
End Function

' Records a finished game once: archive copy in <data>/games, history entry, tutor mistakes,
' daily plan. Two-player games and analysis boards are not archived.
Private Sub Play_RecordGame()
    Dim As ChGame Ptr g = @gPlay.g
    If gPlay.mode <> PM_ENGINE OrElse Game_GetTag(*g, "CTRecorded") = "1" Then Exit Sub
    ' a tournament game always counts, even when it ends very early
    If Game_Ply(*g, Game_MainlineEnd(*g)) < 2 AndAlso gPlay.tourId = "" Then Exit Sub
    Dim As String res
    If g->result = "1/2-1/2" Then
        res = "draw"
    ElseIf (g->result = "1-0" AndAlso gPlay.humanSide = CLR_WHITE) OrElse (g->result = "0-1" AndAlso gPlay.humanSide = CLR_BLACK) Then
        res = "win"
    Else
        res = "loss"
    End If
    Dim As String fn = NowStamp() & "_level" & gPlay.level & ".pgn"
    Game_SetTag(*g, "CTRecorded", "1")
    Game_SetTag(*g, "CTArchive", fn)
    Game_SetTag(*g, "CTPlayerSide", Str(gPlay.humanSide))
    ' the tutor already counted this game's mistakes (an analysis must not count them again)
    If Tutor_Active() Then Game_SetTag(*g, "CTMistakesRecorded", "1")
    If Not Store_WriteAtomic(Path_Join(Path_Join(App_DataDir(), "games"), fn), Pgn_Export(*g)) Then fn = ""
    ' "a<n>" = assistance level: only games without help (2, 3) count for the training rating
    Hist_Add("game", "engine " & gPlay.level & " " & IIf(gPlay.humanSide = CLR_WHITE, "white", "black") & " a" & gPlay.assist, res, fn)
    If gPlay.tourId <> "" Then Tourney_GameFinished(gPlay.tourId, gPlay.tourGame, g->result, fn)
    If Tutor_Active() Then
        For i As Long = 0 To tutEvN - 1
            If tutEvCat(i) <> "" Then Hist_Add("mistake", tutEvCat(i), "game")
        Next
    End If
    Hist_Save()
    For k As Long = 0 To gPlan.n - 1
        If gPlan.items(k).kind = PI_GAME AndAlso gPlan.day = Prog_Today() Then gPlan.items(k).done = 1
    Next
    Plan_Save()
    Play_Autosave()
End Sub

Private Sub Play_OpenReport()
    Dim As ChGame Ptr g = @gPlay.g
    Dim As Long side = -1
    If gPlay.mode = PM_ENGINE Then side = gPlay.humanSide
    If Game_GetTag(*g, "CTPlayerSide") <> "" Then side = ValInt(Game_GetTag(*g, "CTPlayerSide"))
    Report_Open(*g, side, Game_GetTag(*g, "CTArchive"))
    App_Go(SCR_REPORT)
End Sub

Private Sub Play_Dialogs()
    Dim As ChPos Ptr p = Game_Pos(gPlay.g)
    Dim As Long bh = Ui_S(42)
    Select Case gPlay.dlg
    Case DLG_RESIGN
        Dim As URect r = Ui_DialogBegin(Ui_S(520), Ui_S(230), Tr("dlg.resign.title"))
        Dim As Long rs = IIf(gPlay.mode = PM_ENGINE, gPlay.humanSide, p->side)
        Ui_TextBlock(r.x, r.y, r.w, TrF("dlg.resign.text", Side_Name(rs)), FS_BODY, gTheme.text)
        Dim As Long bw = (r.w - Ui_S(12)) \ 2
        If Ui_Button("dlg.resign.yes", Ui_MirX(r.x, bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("dlg.resign.yes"), BTN_DANGER) Then
            Game_GoTo(gPlay.g, Game_MainlineEnd(gPlay.g))
            Game_SetResult(gPlay.g, TERM_RESIGN, rs)
            Clock_Stop(gPlay.clock, gNow)
            Audio_Play(SND_GAMEEND)
            Play_Autosave()
            gPlay.dlg = DLG_NONE
        End If
        If Ui_Button("dlg.cancel", Ui_MirX(r.x + bw + Ui_S(12), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("dlg.cancel")) OrElse Ui_KeyPressed(KEY_ESC) Then gPlay.dlg = DLG_NONE
    Case DLG_DRAWOFFER
        Dim As URect r = Ui_DialogBegin(Ui_S(540), Ui_S(240), Tr("dlg.draw.title"))
        Ui_TextBlock(r.x, r.y, r.w, TrF("dlg.draw.text", Side_Name(p->side), Side_Name(1 - p->side)), FS_BODY, gTheme.text)
        Dim As Long bw = (r.w - Ui_S(12)) \ 2
        If Ui_Button("dlg.draw.accept", Ui_MirX(r.x, bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("dlg.draw.accept"), BTN_PRIMARY) Then
            Game_SetResult(gPlay.g, TERM_AGREED, -1)
            Clock_Stop(gPlay.clock, gNow)
            Audio_Play(SND_GAMEEND)
            Play_Autosave()
            gPlay.dlg = DLG_NONE
        End If
        If Ui_Button("dlg.draw.decline", Ui_MirX(r.x + bw + Ui_S(12), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("dlg.draw.decline")) OrElse Ui_KeyPressed(KEY_ESC) Then
            gPlay.dlg = DLG_NONE
            Ui_Toast(Tr("dlg.draw.declined"))
        End If
    Case DLG_NEWOPTS
        If NewGame_Dialog() <> 0 Then gPlay.dlg = DLG_NONE
    Case DLG_GAMEOVER
        Dim As Long sumLesson
        Dim As String sumT = Tutor_Summary(sumLesson)
        Dim As Long dh = Ui_S(270) + IIf(sumT <> "", Ui_TextHeight(sumT, FS_SMALL, Ui_S(600)) + Ui_S(60), 0)
        Dim As URect r = Ui_DialogBegin(Ui_S(640), dh, Tr("dlg.over.title"))
        Dim As Long yy = r.y
        yy += Ui_TextBlock(r.x, yy, r.w, Result_Text(gPlay.g), FS_LARGE, gTheme.text, ALIGN_START, FACE_BOLD) + Ui_S(10)
        If sumT <> "" Then
            yy += Ui_TextBlock(r.x, yy, r.w, sumT, FS_SMALL, gTheme.text) + Ui_S(10)
            If sumLesson >= 0 Then
                If Ui_Button("dlg.over.lesson", r.x, yy, r.w, Ui_S(36), TrF("tut.sum.lesson", Course_Lesson(sumLesson)->title(IIf(gSet.lang = LANG_HE, 1, 0))), BTN_NORMAL) Then
                    gPlay.dlg = DLG_NONE
                    Lesson_Open(sumLesson, 0)
                    App_Go(SCR_LESSON)
                End If
                yy += Ui_S(44)
            End If
        End If
        Ui_TextBlock(r.x, yy, r.w, Tr("dlg.over.hint"), FS_BODY, gTheme.textDim)
        Dim As Long bw = (r.w - Ui_S(36)) \ 4
        If gPlay.tourId <> "" Then
            If Ui_Button("dlg.over.tour", Ui_MirX(r.x, bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("tour.back"), BTN_PRIMARY) Then gPlay.dlg = DLG_NONE: Tourney_Show(gPlay.tourId)
        ElseIf Ui_Button("dlg.over.new", Ui_MirX(r.x, bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("play.new"), BTN_PRIMARY) Then
            gPlay.dlg = DLG_NEWOPTS: NewGame_Open(gPlay.mode)
        End If
        If Ui_Button("dlg.over.report", Ui_MirX(r.x + bw + Ui_S(12), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("play.report"), BTN_NORMAL, 1, Tr("tip.report")) Then gPlay.dlg = DLG_NONE: Play_OpenReport()
        If Ui_Button("dlg.over.save", Ui_MirX(r.x + 2 * (bw + Ui_S(12)), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("play.save")) Then gPlay.dlg = DLG_SAVE: gPlay.saveName = "": Ui_SetFocus("dlg.save.name")
        If Ui_Button("dlg.over.close", Ui_MirX(r.x + 3 * (bw + Ui_S(12)), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("dlg.close")) OrElse Ui_KeyPressed(KEY_ESC) Then gPlay.dlg = DLG_NONE
    Case DLG_TUTORWARN
        Dim As Long th = Ui_TextHeight(gPlay.warnText, FS_BODY, Ui_S(560))
        Dim As URect r = Ui_DialogBegin(Ui_S(620), Ui_S(200) + th + IIf(gPlay.warnLesson >= 0, Ui_S(50), 0), Tr("tut.warn.title"))
        Dim As Long yy = r.y
        yy += Ui_TextBlock(r.x, yy, r.w, gPlay.warnText, FS_BODY, gTheme.text) + Ui_S(12)
        If gPlay.warnLesson >= 0 Then
            If Ui_Button("tut.warn.lesson", r.x, yy, r.w, Ui_S(36), TrF("tut.sum.lesson", Course_Lesson(gPlay.warnLesson)->title(IIf(gSet.lang = LANG_HE, 1, 0))), BTN_FLAT) Then
                gPlay.dlg = DLG_NONE
                gPlay.tutPhase = TP_IDLE
                Play_Autosave()
                Lesson_Open(gPlay.warnLesson, 0)
                App_Go(SCR_LESSON)
            End If
        End If
        Dim As Long bw = (r.w - Ui_S(12)) \ 2
        If Ui_Button("tut.warn.back", Ui_MirX(r.x, bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("tut.warn.takeback"), BTN_PRIMARY) Then
            gPlay.dlg = DLG_NONE
            gPlay.tutPhase = TP_IDLE
            Play_Takeback()
        End If
        If Ui_Button("tut.warn.keep", Ui_MirX(r.x + bw + Ui_S(12), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("tut.warn.keep"), BTN_NORMAL) OrElse Ui_KeyPressed(KEY_ESC) Then
            gPlay.dlg = DLG_NONE
            gPlay.tutPhase = TP_IDLE
        End If
    Case DLG_SAVE
        Dim As URect r = Ui_DialogBegin(Ui_S(560), Ui_S(260), Tr("dlg.save.title"))
        Ui_TextBlock(r.x, r.y, r.w, Tr("dlg.save.text"), FS_BODY, gTheme.textDim)
        Dim As Long fr = Ui_TextField("dlg.save.name", r.x, r.y + Ui_S(44), r.w, Ui_S(40), gPlay.saveName, Tr("dlg.save.hint"), 0, 60)
        Dim As Long bw = (r.w - Ui_S(12)) \ 2
        If Ui_Button("dlg.save.ok", Ui_MirX(r.x, bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("play.save"), BTN_PRIMARY) OrElse fr = 2 Then
            Play_SaveTo(gPlay.saveName)
            gPlay.dlg = DLG_NONE
        End If
        If Ui_Button("dlg.cancel", Ui_MirX(r.x + bw + Ui_S(12), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("dlg.cancel")) OrElse Ui_KeyPressed(KEY_ESC) Then gPlay.dlg = DLG_NONE
    Case DLG_LOAD
        Dim As URect r = Ui_DialogBegin(Ui_S(700), Ui_S(520), Tr("dlg.load.title"))
        Dim As Long listH = r.h - bh * 2 - Ui_S(30)
        Dim As Long rowH = Ui_S(36)
        Cv_FillRoundRect(gCv, r.x, r.y, r.w, listH, Ui_S(6), gTheme.inputBg)
        Dim As Long off = Ui_ScrollBegin("dlg.load.list", r.x, r.y, r.w, listH, loadN * rowH + Ui_S(8))
        For i As Long = 0 To loadN - 1
            Dim As Long ry = r.y + Ui_S(4) + i * rowH - off
            If Ui_Button("dlg.load.item" & i, r.x + Ui_S(4), ry, r.w - Ui_S(20), rowH - Ui_S(4), loadTitles(i), IIf(gPlay.loadSel = i, BTN_SELECTED, BTN_FLAT)) Then gPlay.loadSel = i
        Next
        If loadN = 0 Then Ui_TextBlock(r.x + Ui_S(12), r.y + Ui_S(12), r.w - Ui_S(24), Tr("dlg.load.none"), FS_BODY, gTheme.textDim)
        Ui_ScrollEnd()
        Dim As Long by1 = r.y + listH + Ui_S(12)
        Dim As Long bw = (r.w - Ui_S(24)) \ 3
        If Ui_Button("dlg.load.ok", Ui_MirX(r.x, bw, r.x, r.w), by1, bw, bh, Tr("dlg.load.ok"), BTN_PRIMARY, IIf(gPlay.loadSel >= 0, 1, 0)) Then
            Dim As String c
            If File_ReadAll(Path_Join(Path_Join(App_DataDir(), "saves"), loadNames(gPlay.loadSel)), c) Then
                gPlay.dlg = DLG_NONE
                Play_LoadText(c, 0)
            End If
        End If
        If Ui_Button("dlg.load.delete", Ui_MirX(r.x + bw + Ui_S(12), bw, r.x, r.w), by1, bw, bh, Tr("dlg.load.delete"), BTN_DANGER, IIf(gPlay.loadSel >= 0, 1, 0), Tr("tip.deletesave")) Then
            File_Delete(Path_Join(Path_Join(App_DataDir(), "saves"), loadNames(gPlay.loadSel)))
            Play_ListSaves()
        End If
        If Ui_Button("dlg.load.paste", Ui_MirX(r.x + 2 * (bw + Ui_S(12)), bw, r.x, r.w), by1, bw, bh, Tr("dlg.load.paste"), BTN_NORMAL, 1, Tr("tip.paste")) Then
            gPlay.dlg = DLG_NONE
            Play_LoadText(Plat_GetClipboard(), 0)
        End If
        If Ui_Button("dlg.cancel", r.x, by1 + bh + Ui_S(8), r.w, bh, Tr("dlg.cancel")) OrElse Ui_KeyPressed(KEY_ESC) Then gPlay.dlg = DLG_NONE
    End Select
End Sub

' ---- main frame ----

Sub Play_Frame()
    If gPlay.active = 0 Then Play_StartNew(PM_LOCAL, "")
    If gPlay.dlg <> DLG_NONE OrElse aiAskOpen <> 0 Then Ui_Block(1)
    Dim As Long top = App_TopBar()
    Dim As ChGame Ptr g = @gPlay.g
    ' engine work happens every frame (never blocks)
    EngMgr_Poll(gNow)
    If gPlay.mode = PM_ENGINE Then
        Tutor_Tick()
        If Not Tutor_Busy() Then Play_EngineTurn()
    End If
    Play_AnalysisTick()
    ' clocks
    If Play_IsGame() AndAlso CBool(gPlay.clock.enabled <> 0 AndAlso g->term = TERM_NONE) Then
        Dim As Long flag = Clock_Update(gPlay.clock, gNow)
        If flag >= 0 Then
            Game_GoTo(*g, Game_MainlineEnd(*g))
            Game_Timeout(*g, flag)
            Audio_Play(SND_GAMEEND)
            Play_Autosave()
        End If
        If gPlay.clock.running >= 0 Then gUi.anim = 1
    End If
    ' layout
    Dim As Long m = Ui_S(16)
    Dim As Long navH = Ui_S(44)
    Dim As Long availH = gCv.h - top - 2 * m - navH - Ui_S(8)
    Dim As Long bs = availH
    If bs > gCv.w * 60 \ 100 Then bs = gCv.w * 60 \ 100
    bs = ((bs - Ui_S(12)) \ 8) * 8
    Dim As Long bxL = m + Ui_S(6)
    gPlay.bv.x = Ui_MirX(bxL, bs, 0, gCv.w)
    gPlay.bv.y = top + m + Ui_S(6)
    gPlay.bv.size = bs
    gPlay.bv.showCoords = gSet.showCoords: gPlay.bv.showLast = gSet.showLast
    gPlay.bv.showLegal = gSet.showLegal: gPlay.bv.showArrows = gSet.showArrows
    gPlay.bv.autoQueen = gSet.autoQueen
    ' board interaction
    Dim As Long live = IIf(Play_AtLiveEnd(), 1, 0)
    gPlay.bv.interactive = IIf(gPlay.mode = PM_ANALYSIS OrElse (live <> 0 AndAlso g->term = TERM_NONE), 1, 0)
    gPlay.bv.sideMask = 3
    If gPlay.mode = PM_ENGINE Then gPlay.bv.sideMask = IIf(gPlay.humanSide = CLR_WHITE, 1, 2)
    Dim As ChMove um
    Dim As ChPos curPos = *Game_Pos(*g)
    Bv_ClearMarks(gPlay.bv)
    If gPlay.mode = PM_ENGINE Then
        Tutor_BoardMarks(gPlay.bv)
        Dim As Long tcs = Bv_ClickedSquare(gPlay.bv)
        If tcs >= 0 Then Tutor_BoardClick(tcs)
    End If
    If Bv_Frame(gPlay.bv, curPos, um, gNow) Then Play_DoMove(um, IIf(gPlay.bv.dragging, 0, 1))
    ' navigation bar under the board
    Dim As Long ny = gPlay.bv.y + bs + Ui_S(14)
    Dim As Long nbw = Ui_S(54), ngap = Ui_S(8)
    Dim As String navL(0 To 3) = {"|<", "<", ">", ">|"}
    Dim As String navT(0 To 3) = {Tr("tip.navstart"), Tr("tip.navback"), Tr("tip.navfwd"), Tr("tip.navend")}
    Dim As Long navX = gPlay.bv.x
    For i As Long = 0 To 3
        ' the arrows keep their chess meaning (earlier = left) in both languages
        If Ui_Button("play.nav" & i, navX + i * (nbw + ngap), ny, nbw, navH - Ui_S(4), Bidi_Iso(navL(i)), BTN_NORMAL, 1, navT(i)) Then
            Select Case i
            Case 0: Game_GoStart(*g)
            Case 1: Game_Back(*g)
            Case 2: Game_Forward(*g)
            Case 3: Game_GoEnd(*g)
            End Select
            Play_SyncLastMove()
        End If
    Next
    Dim As Long plyNow = Game_Ply(*g, g->cur), plyEnd = Game_Ply(*g, Game_MainlineEnd(*g))
    Dim As Long lblX = navX + 4 * (nbw + ngap) + Ui_S(6)
    Ui_Label(lblX, ny, bs - (lblX - navX), navH - Ui_S(4), TrF("play.plyof", Str(plyNow), Str(plyEnd)), FS_SMALL, gTheme.textDim, ALIGN_LEFT)
    If Play_IsGame() AndAlso live = 0 Then
        Dim As Long rbw = Ui_S(170)
        If Ui_Button("play.return", navX + bs - rbw, ny, rbw, navH - Ui_S(4), Tr("play.return"), BTN_PRIMARY) Then Game_GoEnd(*g): Play_SyncLastMove()
    End If

    ' side panel
    Dim As Long pxL = bxL + bs + Ui_S(28)
    Dim As Long pw = gCv.w - pxL - m
    Dim As Long px = Ui_MirX(pxL, pw, 0, gCv.w)
    Dim As Long py = top + m
    Dim As Long ph = gCv.h - top - 2 * m
    Ui_Panel(px, py, pw, ph)
    Dim As Long ix = px + Ui_S(14), iw = pw - Ui_S(28)
    Dim As Long y = py + Ui_S(12)
    ' mode badge
    Dim As String modeTxt
    Select Case gPlay.mode
    Case PM_LOCAL: modeTxt = Tr("play.mode.local")
    Case PM_ENGINE: modeTxt = TrF("play.mode.engine", Str(gPlay.level))
    Case Else: modeTxt = Tr("play.mode.analysis")
    End Select
    Ui_Badge(IIf(gUi.rtl, ix + iw, ix), y, Ui_S(24), modeTxt, gTheme.accent, gTheme.accentText, IIf(gUi.rtl, 1, 0))
    y += Ui_S(32)
    Dim As Long cardH = Ui_S(58)
    Dim As Long topSide = IIf(gPlay.bv.flipped, CLR_WHITE, CLR_BLACK)
    Play_PlayerCard(ix, y, iw, cardH, topSide)
    y += cardH + Ui_S(8)
    ' status
    Dim As String st = Play_StatusText()
    Dim As Long sth = Ui_TextHeight(st, FS_BODY, iw, FACE_BOLD)
    Ui_TextBlock(ix, y, iw, st, FS_BODY, IIf(g->term <> TERM_NONE, gTheme.accent, gTheme.text), ALIGN_START, FACE_BOLD)
    y += sth + Ui_S(8)
    ' buttons at the bottom, cards above them
    Dim As Long cols = IIf(iw > Ui_S(420), 3, 2)
    Dim As Long bh = Ui_S(38), bgap = Ui_S(8)
    Dim As String bl(0 To 15)
    Dim As String bt(0 To 15)
    Dim As String bid(0 To 15)
    Dim As Long bk(0 To 15), nb = 0
    #macro ADDB(i_, l_, t_, k_)
        bid(nb) = i_: bl(nb) = l_: bt(nb) = t_: bk(nb) = k_: nb += 1
    #endmacro
    If famReturn AndAlso gPlay.mode = PM_ANALYSIS Then ADDB("famback", Tr("fam.backtogame"), Tr("tip.fambacktogame"), BTN_PRIMARY)
    ' the optional AI tutor: on the analysis board and after a game, never during a game
    If gSet.ai.enabled AndAlso (gPlay.mode = PM_ANALYSIS OrElse g->term <> TERM_NONE) Then ADDB("askai", Tr("ai.ask.button"), Tr("tip.askai"), BTN_NORMAL)
    ADDB("new", Tr("play.new"), Tr("tip.new"), BTN_NORMAL)
    ADDB("flip", Tr("play.flip"), Tr("tip.flip"), BTN_NORMAL)
    If gPlay.mode = PM_ENGINE AndAlso gPlay.engSearching Then ADDB("movenow", Tr("play.movenow"), Tr("tip.movenow"), BTN_PRIMARY)
    If Play_IsGame() Then
        If Not (gPlay.mode = PM_ENGINE AndAlso gPlay.assist = ASSIST_TOURNAMENT) Then ADDB("takeback", Tr("play.takeback"), Tr("tip.takeback"), BTN_NORMAL)
        If g->term = TERM_NONE Then
            ADDB("draw", Tr("play.offerdraw"), Tr("tip.offerdraw"), BTN_NORMAL)
            ADDB("resign", Tr("play.resign"), Tr("tip.resign"), BTN_DANGER)
            If Game_CanClaimRep3(*g) OrElse Game_CanClaimFifty(*g) Then ADDB("claim", Tr("play.claim"), Tr("tip.claim"), BTN_PRIMARY)
        End If
    Else
        ADDB("analysis", IIf(gPlay.anaOn, Tr("play.anaoff"), Tr("play.anaon")), Tr("tip.analysis.engine"), IIf(gPlay.anaOn, BTN_SELECTED, BTN_PRIMARY))
        If g->cur > 0 AndAlso Not Game_IsMainline(*g, g->cur) Then
            ADDB("promote", Tr("play.promotevar"), Tr("tip.promotevar"), BTN_NORMAL)
            ADDB("delvar", Tr("play.deletevar"), Tr("tip.deletevar"), BTN_DANGER)
        End If
    End If
    If Game_Ply(*g, Game_MainlineEnd(*g)) >= 2 AndAlso (CBool(g->term <> TERM_NONE) OrElse Not Play_IsGame()) Then ADDB("report", Tr("play.report"), Tr("tip.report"), BTN_NORMAL)
    ADDB("save", Tr("play.save"), Tr("tip.save"), BTN_NORMAL)
    ADDB("load", Tr("play.load"), Tr("tip.load"), BTN_NORMAL)
    ADDB("copypgn", Tr("play.copypgn"), Tr("tip.copypgn"), BTN_NORMAL)
    ADDB("copyfen", Tr("play.copyfen"), Tr("tip.copyfen"), BTN_NORMAL)
    ADDB("paste", Tr("play.paste"), Tr("tip.paste"), BTN_NORMAL)
    ADDB("setup", Tr("play.setup"), Tr("tip.setup"), BTN_NORMAL)
    Dim As Long rows = (nb + cols - 1) \ cols
    Dim As Long gridH = rows * (bh + bgap)
    Dim As Long bottomCardY = py + ph - Ui_S(12) - gridH - cardH - Ui_S(10)
    ' tutor box (against the computer)
    If gPlay.mode = PM_ENGINE Then
        y += Tutor_Panel(ix, y, iw, (bottomCardY - y) * 6 \ 10) + Ui_S(8)
    End If
    ' engine lines above the move list (analysis board)
    If gPlay.mode = PM_ANALYSIS AndAlso gPlay.anaOn Then
        y += Play_AnalysisPanel(ix, y, iw, (bottomCardY - y) \ 2) + Ui_S(8)
    End If
    ' move list fills the middle
    Dim As Long listH = bottomCardY - Ui_S(8) - y
    If listH > Ui_S(60) Then Play_MoveList(ix, y, iw, listH)
    Play_PlayerCard(ix, bottomCardY, iw, cardH, 1 - topSide)
    Dim As Long gy = bottomCardY + cardH + Ui_S(10)
    Dim As Long cw = (iw - (cols - 1) * bgap) \ cols
    For i As Long = 0 To nb - 1
        Dim As Long c = i Mod cols, r = i \ cols
        Dim As Long bxx = Ui_MirX(ix + c * (cw + bgap), cw, ix, iw)
        If Ui_Button("play." & bid(i), bxx, gy + r * (bh + bgap), cw, bh, bl(i), bk(i), 1, bt(i)) Then
            Select Case bid(i)
            Case "new"
                NewGame_Open(gPlay.mode)
                gPlay.dlg = DLG_NEWOPTS
            Case "movenow": Eng_Stop(gEng)
            Case "analysis"
                gPlay.anaOn = 1 - gPlay.anaOn
                gPlay.anaConfigured = 0
            Case "flip": gPlay.bv.flipped = 1 - gPlay.bv.flipped
            Case "takeback": Play_Takeback()
            Case "draw"
                If gPlay.mode = PM_ENGINE Then
                    ' the computer accepts only when its last evaluation says it is worse
                    If gEng.searchCount > 0 AndAlso Opp_EvalForMover(gEng) <= -30 Then
                        Game_GoTo(*g, Game_MainlineEnd(*g))
                        Game_SetResult(*g, TERM_AGREED, -1)
                        Clock_Stop(gPlay.clock, gNow)
                        Audio_Play(SND_GAMEEND)
                        Play_Autosave()
                    Else
                        Ui_Toast(Tr("play.enginedeclines"))
                    End If
                Else
                    gPlay.dlg = DLG_DRAWOFFER
                End If
            Case "resign": gPlay.dlg = DLG_RESIGN
            Case "claim"
                Game_GoTo(*g, Game_MainlineEnd(*g))
                If Game_ClaimDraw(*g) Then Clock_Stop(gPlay.clock, gNow): Audio_Play(SND_GAMEEND): Play_Autosave()
            Case "promote"
                Game_PromoteVariation(*g, g->cur)
                Play_Autosave()
            Case "delvar"
                Dim As Long vn = g->cur
                ' delete the whole variation from its first move
                While vn > 0 AndAlso g->nodes(g->nodes(vn).parent).firstChild = vn
                    vn = g->nodes(vn).parent
                Wend
                If vn > 0 Then Game_DeleteVariation(*g, vn): Play_SyncLastMove(): Play_Autosave()
            Case "report": Play_OpenReport()
            Case "famback": App_Go(SCR_GAMEVIEW)
            Case "askai"
                Dim As AiContext cx
                Dim As ChPos Ptr cp = Game_Pos(*g)
                cx.fen = Pos_ToFEN(*cp)
                cx.sideToMove = cp->side
                cx.learnerSide = IIf(gPlay.mode = PM_ENGINE, gPlay.humanSide, -1)
                If g->cur > 0 Then
                    Dim As ChPos Ptr pp = @g->nodes(g->nodes(g->cur).parent).pos
                    cx.lastMove = pp->fullmove & IIf(pp->side = CLR_WHITE, ".", "...") & g->nodes(g->cur).san
                End If
                ' engine facts only when the analysis belongs to this position
                If gPlay.anaOn AndAlso gPlay.anaNode = g->cur AndAlso gEng.lines(1).valid Then
                    cx.evalText = Eng_ScoreText(gEng.lines(1), cp->side)
                    cx.bestLine = Eng_PvToSan(cx.fen, gEng.lines(1).pv, 8)
                End If
                AiAsk_Open(cx)
            Case "save": gPlay.dlg = DLG_SAVE: gPlay.saveName = "": Ui_SetFocus("dlg.save.name")
            Case "load": Play_ListSaves(): gPlay.dlg = DLG_LOAD
            Case "copypgn"
                Plat_SetClipboard(Pgn_Export(*g))
                Ui_Toast(Tr("play.copiedpgn"), TOAST_GOOD)
            Case "copyfen"
                Plat_SetClipboard(Pos_ToFEN(*Game_Pos(*g)))
                Ui_Toast(Tr("play.copiedfen"), TOAST_GOOD)
            Case "paste": Play_LoadText(Plat_GetClipboard(), IIf(gPlay.mode = PM_ANALYSIS, 1, 0))
            Case "setup"
                Setup_FromPos(*Game_Pos(*g))
                App_Go(SCR_SETUP)
            End Select
        End If
    Next
    ' game-over dialog, once
    If Play_IsGame() AndAlso g->term <> TERM_NONE AndAlso gPlay.overShown = 0 Then
        gPlay.overShown = 1
        gPlay.dlg = DLG_GAMEOVER
        Play_RecordGame()
    End If
    ' keyboard shortcuts
    If gPlay.dlg = DLG_NONE AndAlso gUi.focus <> "board" Then
        If Ui_KeyPressed(KEY_LEFT) Then Game_Back(*g): Play_SyncLastMove()
        If Ui_KeyPressed(KEY_RIGHT) Then Game_Forward(*g): Play_SyncLastMove()
        If Ui_KeyPressed(KEY_HOME) Then Game_GoStart(*g): Play_SyncLastMove()
        If Ui_KeyPressed(KEY_END) Then Game_GoEnd(*g): Play_SyncLastMove()
        If Ui_KeyPressed(Asc("f")) Then gPlay.bv.flipped = 1 - gPlay.bv.flipped
        If Ui_KeyPressed(Asc("z"), KM_CTRL) Then Play_Takeback()
        If Ui_KeyPressed(KEY_ESC) Then App_Go(SCR_MENU)
    End If
    Ui_Block(0)
    Play_Dialogs()
    AiAsk_Frame()
End Sub
