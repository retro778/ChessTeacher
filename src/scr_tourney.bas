' scr_tourney.bas - tournaments: list, creation, table, pairings, the learner's games
' (included by chessteacher.bas)

Dim Shared As Tournament tCur
Dim Shared As Long tLoaded, tListN = -1
Dim Shared As String tListId(0 To 63), tListName(0 To 63)
Dim Shared As Long tListStatus(0 To 63), tListPlace(0 To 63), tListFormat(0 To 63), tListPlayers(0 To 63)
Dim Shared As Long tNewFormat, tNewSize = 1, tNewStrength = 1, tNewClock = 2

Private Function TDir() As String
    Dim As String d = Path_Join(App_DataDir(), "tournaments")
    Dir_Make(d)
    Return d
End Function

Private Function TLang() As Long
    Return IIf(gSet.lang = LANG_HE, 1, 0)
End Function

Function Tourney_PlayerName(ByRef t As Tournament, ByVal p As Long) As String
    If p < 0 Then Return Tr("tour.bye")
    If t.players(p).profile = "" Then Return IIf(gSet.playerName <> "", gSet.playerName, Tr("tour.you"))
    Dim As Long pi = Prof_Find(t.players(p).profile)
    If pi < 0 Then Return t.players(p).profile
    Return Prof_Get(pi)->nm(TLang())
End Function

Private Function PlayerLevel(ByRef t As Tournament, ByVal p As Long) As Long
    Dim As Long pi = Prof_Find(t.players(p).profile)
    If pi < 0 Then Return 0
    Return Prof_Get(pi)->level
End Function

' the learner's strength for seeding and simulation: the training rating, else the usual level
Private Function LearnerStrength() As Long
    Dim As LearnerRating r
    If Rating_Compute(r) Then Return r.value
    Return Level_Strength(gSet.oppLevel)
End Function

Private Sub Tourney_Refresh()
    Dim As String nm()
    Dim As Long n = Dir_List(TDir(), "*.dat", nm())
    tListN = 0
    ' newest first (ids are time stamps)
    For k As Long = n - 1 To 0 Step -1
        Dim As Tournament t
        If tListN < 64 AndAlso Tour_Load(Path_Join(TDir(), nm(k)), t) Then
            tListId(tListN) = t.id: tListName(tListN) = t.name
            tListStatus(tListN) = t.status: tListFormat(tListN) = t.format
            tListPlace(tListN) = Tour_LearnerPlace(t): tListPlayers(tListN) = t.nPlayers
            tListN += 1
        End If
    Next
End Sub

Sub Tourney_Show(ByRef tid As String)
    If Tour_Load(Path_Join(TDir(), tid & ".dat"), tCur) Then
        tLoaded = 1
        App_Go(SCR_TOURNEYVIEW)
    Else
        Ui_Toast(Tr("tour.loaderror"), TOAST_BAD)
        App_Go(SCR_TOURNEYS)
    End If
End Sub

' called when a tournament game on the board has finished
Sub Tourney_GameFinished(ByRef tid As String, ByVal gi As Long, ByRef result As String, ByRef file As String)
    Dim As Tournament t
    If Not Tour_Load(Path_Join(TDir(), tid & ".dat"), t) Then Log_Msg("tournament missing: " & tid): Exit Sub
    If gi < 0 OrElse gi >= t.nGames OrElse t.games(gi).result <> "" Then Exit Sub
    Dim As Long was = t.status
    Tour_SetResult(t, gi, result, file)
    If was <> TS_FINISHED AndAlso t.status = TS_FINISHED Then
        Hist_Add("tournament", t.id, Str(Tour_LearnerPlace(t)), Str(t.nPlayers))
        Hist_Save()
    End If
    If Not Tour_Save(t, TDir()) Then Ui_Toast(Tr("err.save"), TOAST_BAD)
    If tLoaded AndAlso tCur.id = tid Then tCur = t
    tListN = -1
End Sub

' starts the learner's game gi on the board under tournament conditions
Private Sub Tourney_PlayGame(ByVal gi As Long)
    Dim As TGame Ptr tg = @tCur.games(gi)
    Dim As Long opp = IIf(tg->white = 0, tg->black, tg->white)
    Dim As Long pi = Prof_Find(tCur.players(opp).profile)
    If pi < 0 Then Exit Sub
    ' the usual game start, with the tournament's settings (the user's settings are restored)
    Dim As Long sLevel = gSet.oppLevel, sColor = gSet.oppColor, sBase = gSet.clockBaseMin, sInc = gSet.clockIncSec, sAssist = gSet.assist
    gSet.oppLevel = Prof_Get(pi)->level
    gSet.oppColor = IIf(tg->white = 0, 0, 1)
    gSet.clockBaseMin = tCur.timeBase: gSet.clockIncSec = tCur.timeInc
    gSet.assist = ASSIST_TOURNAMENT
    Play_StartNew(PM_ENGINE, "")
    gSet.oppLevel = sLevel: gSet.oppColor = sColor: gSet.clockBaseMin = sBase: gSet.clockIncSec = sInc: gSet.assist = sAssist
    gPlay.profile = Prof_Get(pi)->id
    gPlay.style = Prof_Get(pi)->style
    gPlay.tourId = tCur.id
    gPlay.tourGame = gi
    gPlay.names(IIf(tg->white = 0, 1, 0)) = Prof_Get(pi)->nm(TLang())
    Game_SetTag(gPlay.g, "Event", tCur.name)
    Game_SetTag(gPlay.g, "Round", Str(tg->round))
    Play_Autosave()
    App_Go(SCR_PLAY)
End Sub

' opponents near a target level; strength 0 weaker, 1 similar, 2 stronger, 3 mixed
Private Function PickOpponents(ids() As String, ByVal n As Long, ByVal strength As Long) As Long
    Dim As Long target = 1, best = 999999
    Dim As Long ls = LearnerStrength()
    For lv As Long = 1 To 10
        If Abs(Level_Strength(lv) - ls) < best Then best = Abs(Level_Strength(lv) - ls): target = lv
    Next
    Select Case strength
    Case 0: target -= 1
    Case 2: target += 1
    End Select
    If target < 1 Then target = 1
    If target > 10 Then target = 10
    Dim As Long used(0 To 63), got = 0
    ReDim ids(0 To n)
    ' mixed: spread over a wider range around the target
    Dim As Long spreadMul = IIf(strength = 3, 2, 1)
    For k As Long = 0 To n - 1
        Dim As Long bi = -1, bd = 999
        For i As Long = 0 To Prof_Count() - 1
            If used(i) Then Continue For
            Dim As Long d = Abs(Prof_Get(i)->level - target) * 10 \ spreadMul
            ' alternate above / below the target for variety
            If (k Mod 2 = 1) AndAlso Prof_Get(i)->level < target Then d += 3
            If d < bd Then bd = d: bi = i
        Next
        If bi < 0 Then Exit For
        used(bi) = 1
        ids(got) = Prof_Get(bi)->id
        got += 1
    Next
    Return got
End Function

Private Function FormatName(ByVal f As Long) As String
    Select Case f
    Case TF_DRR: Return Tr("tour.f.drr")
    Case TF_KO: Return Tr("tour.f.ko")
    End Select
    Return Tr("tour.f.rr")
End Function

' ---------------- list and creation ----------------

Sub TourneyList_Frame()
    If tListN < 0 Then Tourney_Refresh()
    Dim As Long top = App_TopBar()
    Dim As Long m = Ui_S(18)
    Dim As Long lang = TLang()
    Dim As Long colW = (gCv.w - 3 * m) \ 2
    Dim As Long ph = gCv.h - top - 2 * m
    Dim As Long px = Ui_MirX(m, colW, 0, gCv.w), py = top + m
    Ui_Panel(px, py, colW, ph)
    Dim As Long ix = px + Ui_S(16), iw = colW - Ui_S(32)
    Dim As Long y = py + Ui_S(12)
    Ui_Label(ix, y, iw, Ui_S(36), Tr("tour.title"), FS_TITLE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    y += Ui_S(44)
    ' training rating (clearly labelled)
    Dim As LearnerRating r
    Dim As String rt
    If Rating_Compute(r) Then
        rt = TrF(IIf(r.games < RATING_PROVISIONAL, "tour.rating.prov", "tour.rating"), Bidi_Iso(Str(r.value)), Bidi_Iso(Str(r.games)))
    Else
        rt = TrF("tour.rating.none", Bidi_Iso(Str(RATING_MIN_GAMES)), Bidi_Iso(Str(r.games)))
    End If
    y += Ui_TextBlock(ix, y, iw, rt & " " & Tr("tour.rating.note"), FS_SMALL, gTheme.textDim) + Ui_S(12)
    Dim As Long listY = y, listH = py + ph - Ui_S(12) - y
    Static As Long contentH
    Dim As Long off = Ui_ScrollBegin("tour.list", px + 2, listY, colW - 4, listH, contentH)
    Dim As Long ly = listY - off
    Dim As String openId
    If tListN = 0 Then ly += Ui_TextBlock(ix, ly, iw, Tr("tour.none"), FS_BODY, gTheme.textDim) + Ui_S(8)
    For k As Long = 0 To tListN - 1
        Dim As Long cardH = Ui_S(64)
        Dim As Long hov = IIf(Ui_Hover(ix, ly, iw, cardH), 1, 0)
        Cv_FillRoundRect(gCv, ix, ly, iw, cardH, Ui_S(8), IIf(hov, gTheme.buttonHover, gTheme.panelAlt))
        Ui_Label(ix + Ui_S(12), ly + Ui_S(6), iw - Ui_S(24), Ui_S(26), tListName(k), FS_BODY, gTheme.text, ALIGN_START, FACE_BOLD)
        Dim As String st = FormatName(tListFormat(k)) & "  " & Utf8_Encode(&h00B7) & "  " & TrF("tour.players", Bidi_Iso(Str(tListPlayers(k)))) & "  " & Utf8_Encode(&h00B7) & "  "
        If tListStatus(k) = TS_FINISHED Then
            st &= Utf8_Encode(&h2714) & " " & TrF("tour.finishedplace", Bidi_Iso(Str(tListPlace(k))))
        Else
            st &= Utf8_Encode(&h25D0) & " " & Tr("tour.running")
        End If
        Ui_Label(ix + Ui_S(12), ly + Ui_S(34), iw - Ui_S(24), Ui_S(22), st, FS_SMALL, gTheme.textDim)
        If hov Then
            gUi.cursor = CURSOR_HAND
            If gIn.mPressed Then openId = tListId(k)
        End If
        ly += cardH + Ui_S(8)
    Next
    contentH = ly + off - listY
    Ui_ScrollEnd()
    ' new tournament
    Dim As Long rx = Ui_MirX(2 * m + colW, colW, 0, gCv.w)
    Ui_Panel(rx, py, colW, ph)
    Dim As Long jx = rx + Ui_S(16), jw = colW - Ui_S(32)
    Dim As Long yy = py + Ui_S(12)
    Ui_Label(jx, yy, jw, Ui_S(32), Tr("tour.new"), FS_LARGE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    yy += Ui_S(40)
    Dim As Long rh = Ui_S(38)
    Ui_Choice("tour.format", jx, yy, jw, rh, Tr("tour.format"), Tr("tour.f.rr") & "|" & Tr("tour.f.drr") & "|" & Tr("tour.f.ko"), tNewFormat)
    yy += rh + Ui_S(8)
    Dim As String sizes = IIf(tNewFormat = TF_KO, "4|8", "4|6|8")
    If tNewFormat = TF_KO AndAlso tNewSize > 1 Then tNewSize = 1
    Ui_Choice("tour.size", jx, yy, jw, rh, Tr("tour.size"), sizes, tNewSize)
    yy += rh + Ui_S(8)
    Ui_Choice("tour.strength", jx, yy, jw, rh, Tr("tour.strength"), Tr("tour.s.0") & "|" & Tr("tour.s.1") & "|" & Tr("tour.s.2") & "|" & Tr("tour.s.3"), tNewStrength)
    yy += rh + Ui_S(8)
    Ui_Choice("tour.clock", jx, yy, jw, rh, Tr("dlg.new.clock"), Tr("clock.none") & "|5+3|10+5|15+10|25+10", tNewClock)
    yy += rh + Ui_S(10)
    ' preview of the opponents
    Dim As Long sz(0 To 2) = {4, 6, 8}
    Dim As Long nPl = IIf(tNewFormat = TF_KO, IIf(tNewSize = 0, 4, 8), sz(tNewSize))
    Dim As String ids()
    Dim As Long nOpp = PickOpponents(ids(), nPl - 1, tNewStrength)
    Dim As String prev
    For k As Long = 0 To nOpp - 1
        Dim As OppProfile Ptr pp = Prof_Get(Prof_Find(ids(k)))
        prev &= IIf(k > 0, !"\n", "") & Utf8_Encode(&h2022) & " **" & pp->nm(lang) & "** (" & TrF("opp.level", Bidi_Iso(Str(pp->level))) & ") - " & pp->desc(lang)
    Next
    yy += Ui_TextBlock(jx, yy, jw, prev, FS_SMALL, gTheme.text) + Ui_S(8)
    yy += Ui_TextBlock(jx, yy, jw, Tr("tour.conditions"), FS_SMALL, gTheme.textDim) + Ui_S(8)
    Dim As Long bh = Ui_S(42), bgap = Ui_S(10)
    Dim As Long btnY = py + ph - Ui_S(14) - bh
    Dim As Long cw = (jw - bgap) \ 2
    If Ui_Button("tour.create", Ui_MirX(jx, cw, jx, jw), btnY, cw, bh, Tr("tour.create"), BTN_PRIMARY, IIf(nOpp = nPl - 1, 1, 0)) Then
        Dim As String d = Date, tm = Time
        Dim As String tid = Mid(d, 7, 4) & Left(d, 2) & Mid(d, 4, 2) & "_" & Left(tm, 2) & Mid(tm, 4, 2) & Right(tm, 2)
        Dim As Long nmb = tListN + 1
        Dim As Tournament t
        Tour_Create(t, tid, TrF("tour.defaultname", Str(nmb)), tNewFormat, ids(), nOpp, LearnerStrength(), CULng(Timer * 1000) Or 1)
        Dim As Long mins(0 To 4) = {0, 5, 10, 15, 25}, incs(0 To 4) = {0, 3, 5, 10, 10}
        t.timeBase = mins(tNewClock): t.timeInc = incs(tNewClock)
        t.created = Prog_Today()
        If Tour_Save(t, TDir()) Then
            Hist_Add("tournament", t.id, "start", Str(t.nPlayers))
            Hist_Save()
            tListN = -1
            Tourney_Show(t.id)
            Exit Sub
        Else
            Ui_Toast(Tr("err.save"), TOAST_BAD)
        End If
    End If
    If Ui_Button("tour.backmenu", Ui_MirX(jx + cw + bgap, cw, jx, jw), btnY, cw, bh, Tr("dlg.back"), BTN_NORMAL) OrElse Ui_KeyPressed(KEY_ESC) Then App_Go(SCR_MENU)
    If openId <> "" Then Tourney_Show(openId)
End Sub

' ---------------- one tournament ----------------

Private Function ResultText(ByRef res As String) As String
    Select Case res
    Case "1-0": Return "1-0"
    Case "0-1": Return "0-1"
    Case "1/2-1/2": Return Utf8_Encode(&h00BD) & "-" & Utf8_Encode(&h00BD)
    End Select
    Return "-"
End Function

Private Function PtsText(ByVal p As Single) As String
    Dim As Long whole = Int(p)
    Return IIf(whole > 0 OrElse p < 0.5, Str(whole), "") & IIf(p - whole >= 0.5, Utf8_Encode(&h00BD), "")
End Function

Sub TourneyView_Frame()
    If tLoaded = 0 Then App_Go(SCR_TOURNEYS): Exit Sub
    Dim As Long top = App_TopBar()
    Dim As Long m = Ui_S(18)
    Dim As Long ph = gCv.h - top - 2 * m
    Dim As Long colW = (gCv.w - 3 * m) * 55 \ 100
    Dim As Long px = Ui_MirX(m, colW, 0, gCv.w), py = top + m
    Ui_Panel(px, py, colW, ph)
    Dim As Long ix = px + Ui_S(16), iw = colW - Ui_S(32)
    Dim As Long y = py + Ui_S(12)
    Ui_Label(ix, y, iw, Ui_S(34), tCur.name, FS_TITLE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    y += Ui_S(40)
    Dim As String tc = IIf(tCur.timeBase = 0, Tr("clock.none"), Bidi_Iso(tCur.timeBase & "+" & tCur.timeInc))
    Dim As Long cr = Tour_CurrentRound(tCur)
    Dim As String info = FormatName(tCur.format) & "  " & Utf8_Encode(&h00B7) & "  " & TrF("tour.players", Bidi_Iso(Str(tCur.nPlayers))) & "  " & Utf8_Encode(&h00B7) & "  " & tc & "  " & Utf8_Encode(&h00B7) & "  "
    If tCur.status = TS_FINISHED Then
        info &= TrF("tour.finishedplace", Bidi_Iso(Str(Tour_LearnerPlace(tCur))))
    Else
        info &= TrF("tour.round", Bidi_Iso(cr & "/" & tCur.rounds))
    End If
    Ui_Label(ix, y, iw, Ui_S(22), info, FS_SMALL, gTheme.textDim)
    y += Ui_S(30)
    ' standings table: rank, name, level, points, games, SB, wins (numbers, the learner marked)
    Dim As TStanding st()
    Dim As Long n = Tour_Standings(tCur, st())
    Dim As Long rowH = Ui_S(30)
    Dim As Long cRank = Ui_S(36), cPts = Ui_S(64), cGames = Ui_S(64), cSB = Ui_S(70), cWins = Ui_S(60)
    Dim As Long cName = iw - cRank - cPts - cGames - cSB - cWins
    Dim As Long hx = ix
    #macro CELL(xoff_, w_, txt_, col_, face_, al_)
        Txt_DrawBox(gCv, Ui_MirX(ix + (xoff_), (w_), ix, iw), y, (w_), rowH, txt_, face_, Ui_FS(FS_SMALL), col_, al_, 0)
    #endmacro
    Cv_FillRect(gCv, ix, y + rowH - 1, iw, 1, gTheme.border)
    CELL(0, cRank, "#", gTheme.textDim, FACE_BOLD, ALIGN_CENTER)
    CELL(cRank, cName, Tr("tour.col.player"), gTheme.textDim, FACE_BOLD, IIf(gUi.rtl, ALIGN_RIGHT, ALIGN_LEFT))
    CELL(cRank + cName, cPts, Tr("tour.col.points"), gTheme.textDim, FACE_BOLD, ALIGN_CENTER)
    CELL(cRank + cName + cPts, cGames, Tr("tour.col.games"), gTheme.textDim, FACE_BOLD, ALIGN_CENTER)
    CELL(cRank + cName + cPts + cGames, cSB, Tr("tour.col.sb"), gTheme.textDim, FACE_BOLD, ALIGN_CENTER)
    CELL(cRank + cName + cPts + cGames + cSB, cWins, Tr("tour.col.wins"), gTheme.textDim, FACE_BOLD, ALIGN_CENTER)
    y += rowH + Ui_S(2)
    For k As Long = 0 To n - 1
        Dim As Long p = st(k).player
        If p = 0 Then Cv_FillRoundRect(gCv, ix, y, iw, rowH, Ui_S(6), Col_Mix(gTheme.panelAlt, gTheme.accent, 0.15))
        Dim As String nm = Tourney_PlayerName(tCur, p)
        If p > 0 Then nm &= "  (" & TrF("opp.level", Str(PlayerLevel(tCur, p))) & ")"
        CELL(0, cRank, Str(st(k).rank), gTheme.text, FACE_BOLD, ALIGN_CENTER)
        CELL(cRank, cName, nm, gTheme.text, IIf(p = 0, FACE_BOLD, FACE_REGULAR), IIf(gUi.rtl, ALIGN_RIGHT, ALIGN_LEFT))
        CELL(cRank + cName, cPts, PtsText(st(k).points), gTheme.text, FACE_BOLD, ALIGN_CENTER)
        CELL(cRank + cName + cPts, cGames, Str(st(k).played), gTheme.text, FACE_REGULAR, ALIGN_CENTER)
        CELL(cRank + cName + cPts + cGames, cSB, Str(CLng(st(k).sb * 100) / 100), gTheme.textDim, FACE_REGULAR, ALIGN_CENTER)
        CELL(cRank + cName + cPts + cGames + cSB, cWins, Str(st(k).wins), gTheme.textDim, FACE_REGULAR, ALIGN_CENTER)
        y += rowH + Ui_S(2)
    Next
    y += Ui_S(10)
    ' tie-break explanation and simulation note
    Dim As Long bh = Ui_S(42), bgap = Ui_S(10)
    Dim As Long btnY = py + ph - Ui_S(14) - bh
    Dim As Long areaH = btnY - Ui_S(8) - y
    Static As Long expH
    Dim As Long eoff = Ui_ScrollBegin("tour.expl", px + 2, y, colW - 4, areaH, expH)
    Dim As Long ey = y - eoff
    ey += Ui_TextBlock(ix, ey, iw, Tr(IIf(tCur.format = TF_KO, "tour.tb.ko", "tour.tb.rr")), FS_SMALL, gTheme.textDim) + Ui_S(6)
    ey += Ui_TextBlock(ix, ey, iw, Tr("tour.simnote"), FS_SMALL, gTheme.textDim) + Ui_S(6)
    expH = ey + eoff - y
    Ui_ScrollEnd()
    ' next game / result
    Dim As Long gi = Tour_NextLearnerGame(tCur)
    Dim As Long cw = (iw - bgap) \ 2
    If gi >= 0 Then
        Dim As TGame Ptr tg = @tCur.games(gi)
        Dim As Long opp = IIf(tg->white = 0, tg->black, tg->white)
        Dim As String lab = TrF("tour.play", Tourney_PlayerName(tCur, opp), Tr(IIf(tg->white = 0, "side.white", "side.black")))
        ' a started game of this round can be continued from the autosave
        If gPlay.active AndAlso gPlay.tourId = tCur.id AndAlso gPlay.tourGame = gi AndAlso gPlay.g.term = TERM_NONE Then
            If Ui_Button("tour.continue", Ui_MirX(ix, cw, ix, iw), btnY, cw, bh, Tr("tour.continuegame"), BTN_PRIMARY) Then App_Go(SCR_PLAY)
        ElseIf Ui_Button("tour.playbtn", Ui_MirX(ix, cw, ix, iw), btnY, cw, bh, lab, BTN_PRIMARY, 1, Tr("tip.tourplay")) Then
            Tourney_PlayGame(gi)
            Exit Sub
        End If
    ElseIf tCur.status = TS_FINISHED Then
        Ui_Label(Ui_MirX(ix, cw, ix, iw), btnY, cw, bh, Utf8_Encode(&h2714) & " " & TrF("tour.finishedplace", Bidi_Iso(Str(Tour_LearnerPlace(tCur)))), FS_BODY, gTheme.good, ALIGN_CENTER, FACE_BOLD)
    Else
        ' the learner is out of a knockout, or has a bye: the rest is simulated
        If Ui_Button("tour.finish", Ui_MirX(ix, cw, ix, iw), btnY, cw, bh, Tr("tour.simulaterest"), BTN_PRIMARY) Then
            For gg As Long = 0 To tCur.nGames - 1
                If tCur.games(gg).result = "" Then tCur.games(gg).simulated = 1
            Next
            Tour_Advance(tCur)
            If tCur.status = TS_FINISHED Then Hist_Add("tournament", tCur.id, Str(Tour_LearnerPlace(tCur)), Str(tCur.nPlayers)): Hist_Save()
            Tour_Save(tCur, TDir())
            tListN = -1
        End If
    End If
    If Ui_Button("tour.tolist", Ui_MirX(ix + cw + bgap, cw, ix, iw), btnY, cw, bh, Tr("tour.all"), BTN_NORMAL) OrElse Ui_KeyPressed(KEY_ESC) Then App_Go(SCR_TOURNEYS)

    ' rounds and pairings
    Dim As Long rx = Ui_MirX(2 * m + colW, gCv.w - 3 * m - colW, 0, gCv.w), rw = gCv.w - 3 * m - colW
    Ui_Panel(rx, py, rw, ph)
    Dim As Long jx = rx + Ui_S(16), jw = rw - Ui_S(32)
    Dim As Long yy = py + Ui_S(12)
    Ui_Label(jx, yy, jw, Ui_S(30), Tr("tour.pairings"), FS_LARGE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    yy += Ui_S(36)
    Static As Long pairH
    Dim As Long poff = Ui_ScrollBegin("tour.pairs", rx + 2, yy, rw - 4, py + ph - Ui_S(12) - yy, pairH)
    Dim As Long qy = yy - poff
    For r As Long = 1 To tCur.rounds
        Dim As Long any1 = 0
        For g As Long = 0 To tCur.nGames - 1
            If tCur.games(g).round = r Then any1 = 1: Exit For
        Next
        If any1 = 0 Then Continue For
        Ui_Label(jx, qy, jw, Ui_S(24), TrF(IIf(tCur.format = TF_KO, "tour.stage", "tour.roundn"), Str(r)), FS_SMALL, IIf(r = cr, gTheme.accent, gTheme.textDim), ALIGN_START, FACE_BOLD)
        qy += Ui_S(26)
        For g As Long = 0 To tCur.nGames - 1
            With tCur.games(g)
                If .round <> r Then Continue For
                Dim As String pl = Tourney_PlayerName(tCur, .white) & "  " & Utf8_Encode(&h2013) & "  " & Tourney_PlayerName(tCur, .black)
                Dim As String rs = Bidi_Iso(ResultText(.result)) & IIf(.simulated AndAlso .result <> "", " " & Utf8_Encode(&h2248), "")
                Dim As Long mine = IIf(.white = 0 OrElse .black = 0, 1, 0)
                Dim As Long resW = Ui_S(80)
                Ui_Label(Ui_MirX(jx, jw - resW, jx, jw), qy, jw - resW, Ui_S(22), pl, FS_SMALL, IIf(mine, gTheme.text, gTheme.textDim), ALIGN_START, IIf(mine, FACE_BOLD, FACE_REGULAR))
                Ui_Label(Ui_MirX(jx + jw - resW, resW, jx, jw), qy, resW, Ui_S(22), rs, FS_SMALL, gTheme.text, ALIGN_CENTER)
                qy += Ui_S(24)
            End With
        Next
        qy += Ui_S(6)
    Next
    qy += Ui_TextBlock(jx, qy, jw, TrF("tour.legend", Utf8_Encode(&h2248)), FS_SMALL, gTheme.textDim)
    pairH = qy + poff - yy + Ui_S(8)
    Ui_ScrollEnd()
End Sub
