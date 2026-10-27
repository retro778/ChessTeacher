' scr_games.bas - famous games: list, replay with commentary, guess the move, questions
' (included by chessteacher.bas)

Dim Shared As Long famLoaded, famSel, famFilter
Dim Shared As String famLoadErr
Dim Shared As ChGame famG
Dim Shared As Long famIdx = -1, famN, famAt
Dim Shared As Long famNode(0 To 600)
Dim Shared As Long famAuto, famSpeed = 1
Dim Shared As Double famNextAt
Dim Shared As BoardView famBv
' guess the move
Dim Shared As Long famGuess, famTries, famGuessDone, famRecorded
Dim Shared As Single famPoints
Dim Shared As Long famPointsN
Dim Shared As String famFeedback, famAnswered
Dim Shared As Long famFbKind, famHint

Function Famous_EnsureLoaded() As Boolean
    If famLoaded Then Return famLoadErr = ""
    famLoaded = 1
    If Not Famous_Load(Path_Join(Path_Join(App_ResDir(), "data"), "games"), famLoadErr) Then
        Log_Msg("famous games: " & famLoadErr)
        Return False
    End If
    Dim As String errs()
    Dim As Long ne = Famous_Validate(errs())
    For k As Long = 0 To ne - 1
        Log_Msg("famous games: " & errs(k))
    Next
    Return True
End Function

Private Function FLang() As Long
    Return IIf(gSet.lang = LANG_HE, 1, 0)
End Function

' best guess-the-move score from the history, -1 if never done
Private Function FamBest(ByRef id As String) As Long
    Dim As Long best = -1
    For i As Long = 0 To Hist_Count() - 1
        Dim As HistEntry Ptr h = Hist_At(i)
        If h->kind = "famous" AndAlso h->detail = id AndAlso ValInt(h->result) > best Then best = ValInt(h->result)
    Next
    Return best
End Function

Sub Famous_Open(ByVal i As Long, ByVal guessMode As Long)
    famIdx = i
    Game_Init(famG, "")
    If Not Famous_BuildGame(i, famG) Then famIdx = -1: Exit Sub
    famN = 0
    famNode(0) = 0
    Dim As Long nd = 0
    While famG.nodes(nd).firstChild >= 0 AndAlso famN < 600
        nd = famG.nodes(nd).firstChild
        famN += 1
        famNode(famN) = nd
    Wend
    famAt = 0
    famAuto = 0
    famGuess = guessMode
    famTries = 0: famPoints = 0: famPointsN = 0: famGuessDone = 0: famRecorded = 0
    famFeedback = "": famFbKind = 0: famAnswered = "|": famHint = 0
    Bv_Init(famBv)
    ' in guess mode the learner plays the winning side
    famBv.flipped = IIf(guessMode <> 0 AndAlso Famous_Get(i)->result = "0-1", 1, 0)
End Sub

' label of the next move (the one about to be played), "" at the end
Private Function NextLbl() As String
    If famAt >= famN Then Return ""
    Return Famous_Label(famG, famNode(famAt + 1))
End Function

Private Function QuestionPending() As Long
    If famIdx < 0 Then Return -1
    Dim As String l = NextLbl()
    If l = "" OrElse InStr(famAnswered, "|" & l & "|") > 0 Then Return -1
    Return Famous_QuestionIdx(famIdx, l)
End Function

Private Function GuessPending() As Boolean
    If famGuess = 0 OrElse famIdx < 0 Then Return False
    Dim As String l = NextLbl()
    Return l <> "" AndAlso Famous_GuessIdx(famIdx, l) >= 0
End Function

Private Sub FamStep(ByVal d As Long)
    famAt += d
    If famAt < 0 Then famAt = 0
    If famAt > famN Then famAt = famN
    famFeedback = "": famFbKind = 0: famHint = 0: famTries = 0
    If famAt > 0 Then
        Dim As ChMove m = famG.nodes(famNode(famAt)).mv
        Bv_SetLastMove(famBv, m.from, m.dest)
    Else
        Bv_SetLastMove(famBv, -1, -1)
    End If
End Sub

' a guess point resolved: points 1 / 0.5 / 0, then the game move is played
Private Sub GuessResolve(ByVal pts As Single, ByRef msg As String, ByVal kind As Long)
    famPoints += pts
    famPointsN += 1
    Dim As ChMove m = famG.nodes(famNode(famAt + 1)).mv
    Bv_Animate(famBv, m, gNow)
    FamStep(1)
    famFeedback = msg: famFbKind = kind
    Audio_Play(IIf(pts > 0, SND_SUCCESS, SND_MOVE))
End Sub

Private Sub FamRecord()
    If famRecorded OrElse famGuess = 0 OrElse famPointsN = 0 Then Exit Sub
    famRecorded = 1
    Hist_Add("famous", Famous_Get(famIdx)->id, Str(CLng(famPoints * 100 / famPointsN)))
    Hist_Save()
End Sub

Private Function SchoolName(ByRef s As String) As String
    Return Tr("school." & s)
End Function

' ---------------- list ----------------

Sub FamousList_Frame()
    Dim As Long top = App_TopBar()
    Dim As Long m = Ui_S(18)
    If Not Famous_EnsureLoaded() Then
        Ui_Panel(m, top + m, gCv.w - 2 * m, Ui_S(120))
        Ui_TextBlock(m + Ui_S(20), top + m + Ui_S(20), gCv.w - 2 * m - Ui_S(40), Tr("fam.loaderror"), FS_BODY, gTheme.danger)
        If Ui_KeyPressed(KEY_ESC) Then App_Go(SCR_COURSE)
        Exit Sub
    End If
    Dim As Long lang = FLang()
    Dim As Long colW = Ui_S(470)
    If colW > gCv.w * 45 \ 100 Then colW = gCv.w * 45 \ 100
    Dim As Long ph = gCv.h - top - 2 * m
    Dim As Long px = Ui_MirX(m, colW, 0, gCv.w), py = top + m
    Ui_Panel(px, py, colW, ph)
    Dim As Long ix = px + Ui_S(16), iw = colW - Ui_S(32)
    Dim As Long y = py + Ui_S(12)
    Ui_Label(ix, y, iw, Ui_S(36), Tr("fam.title"), FS_TITLE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    y += Ui_S(44)
    Ui_Choice("fam.filter", ix, y, iw, Ui_S(38), Tr("fam.filter"), Tr("fam.all") & "|" & SchoolName("romantic") & "|" & SchoolName("classical") & "|" & SchoolName("hypermodern") & "|" & SchoolName("modern"), famFilter)
    y += Ui_S(48)
    Dim As String filt
    Select Case famFilter
    Case 1: filt = "romantic"
    Case 2: filt = "classical"
    Case 3: filt = "hypermodern"
    Case 4: filt = "modern"
    End Select
    Dim As Long listY = y, listH = py + ph - Ui_S(12) - y
    Static As Long contentH
    Dim As Long off = Ui_ScrollBegin("fam.list", px + 2, listY, colW - 4, listH, contentH)
    Dim As Long ly = listY - off
    Dim As Long firstShown = -1
    For i As Long = 0 To Famous_Count() - 1
        Dim As FamousGame Ptr fp = Famous_Get(i)
        If filt <> "" AndAlso fp->school <> filt Then Continue For
        If firstShown < 0 Then firstShown = i
        Dim As String sub1 = Bidi_Iso(fp->white & " - " & fp->black) & "  " & Utf8_Encode(&h00B7) & "  " & Bidi_Iso(Left(fp->date, 4)) & "  " & Utf8_Encode(&h00B7) & "  " & SchoolName(fp->school)
        Dim As Long best = FamBest(fp->id)
        If best >= 0 Then sub1 &= "  " & Utf8_Encode(&h00B7) & "  " & Utf8_Encode(&h2714) & " " & Bidi_Iso(best & "%")
        ' long player names wrap instead of being cut
        Dim As Long cardH = Ui_S(40) + Ui_TextHeight(sub1, FS_SMALL, iw - Ui_S(24)) + Ui_S(8)
        Dim As Long sel = IIf(famSel = i, 1, 0)
        Dim As Long hov = IIf(Ui_Hover(ix, ly, iw, cardH), 1, 0)
        Cv_FillRoundRect(gCv, ix, ly, iw, cardH, Ui_S(8), IIf(sel, Col_Mix(gTheme.panelAlt, gTheme.accent, 0.15), IIf(hov, gTheme.buttonHover, gTheme.panelAlt)))
        If sel Then Cv_RoundRectOutline(gCv, ix, ly, iw, cardH, Ui_S(8), 2, gTheme.accent)
        Ui_Label(ix + Ui_S(12), ly + Ui_S(6), iw - Ui_S(24), Ui_S(26), fp->title(lang), FS_BODY, gTheme.text, ALIGN_START, FACE_BOLD)
        Ui_TextBlock(ix + Ui_S(12), ly + Ui_S(36), iw - Ui_S(24), sub1, FS_SMALL, gTheme.textDim)
        If hov Then
            gUi.cursor = CURSOR_HAND
            If gIn.mPressed Then famSel = i
        End If
        ly += cardH + Ui_S(8)
    Next
    contentH = ly + off - listY
    Ui_ScrollEnd()
    If famSel < 0 OrElse famSel >= Famous_Count() Then famSel = 0
    If filt <> "" AndAlso Famous_Get(famSel)->school <> filt AndAlso firstShown >= 0 Then famSel = firstShown
    ' details of the selected game
    Dim As FamousGame Ptr fp = Famous_Get(famSel)
    Dim As Long rxL = m * 2 + colW, rw = gCv.w - rxL - m
    Dim As Long rx = Ui_MirX(rxL, rw, 0, gCv.w)
    Ui_Panel(rx, py, rw, ph)
    Dim As Long jx = rx + Ui_S(18), jw = rw - Ui_S(36)
    Dim As Long yy = py + Ui_S(12)
    Ui_Label(jx, yy, jw, Ui_S(36), fp->title(lang), FS_TITLE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    yy += Ui_S(42)
    Dim As String facts = TrF("fam.players", Bidi_Iso(fp->white), Bidi_Iso(fp->black)) & !"\n" & _
        fp->event(lang) & ", " & Bidi_Iso(fp->date) & "   " & TrF("fam.result", Bidi_Iso(fp->result)) & !"\n" & _
        TrF("fam.opening", fp->opening(lang)) & "   " & Utf8_Encode(&h00B7) & "   " & TrF("fam.school", SchoolName(fp->school))
    yy += Ui_TextBlock(jx, yy, jw, facts, FS_SMALL, gTheme.textDim) + Ui_S(12)
    yy += Ui_TextBlock(jx, yy, jw, fp->intro(lang), FS_BODY, gTheme.text) + Ui_S(12)
    If fp->srcnote(lang) <> "" Then yy += Ui_TextBlock(jx, yy, jw, Utf8_Encode(&h2139) & " " & fp->srcnote(lang), FS_SMALL, gTheme.textDim) + Ui_S(8)
    yy += Ui_TextBlock(jx, yy, jw, TrF("fam.source", Bidi_Iso(fp->source), Bidi_Iso(fp->checked)), FS_SMALL, gTheme.textDim) + Ui_S(8)
    Dim As Long bh = Ui_S(42), bgap = Ui_S(10)
    Dim As Long btnY = py + ph - Ui_S(14) - bh
    Dim As Long cw = (jw - 2 * bgap) \ 3
    If Ui_Button("fam.replay", Ui_MirX(jx, cw, jx, jw), btnY, cw, bh, Tr("fam.replay"), BTN_PRIMARY, 1, Tr("tip.famreplay")) Then Famous_Open(famSel, 0): App_Go(SCR_GAMEVIEW)
    If Ui_Button("fam.guess", Ui_MirX(jx + cw + bgap, cw, jx, jw), btnY, cw, bh, Tr("fam.guessmode"), BTN_NORMAL, 1, Tr("tip.famguess")) Then Famous_Open(famSel, 1): App_Go(SCR_GAMEVIEW)
    If Ui_Button("fam.back", Ui_MirX(jx + 2 * (cw + bgap), cw, jx, jw), btnY, cw, bh, Tr("dlg.back"), BTN_NORMAL) OrElse Ui_KeyPressed(KEY_ESC) Then App_Go(SCR_COURSE)
End Sub

' ---------------- viewer ----------------

Sub FamousView_Frame()
    If famIdx < 0 Then App_Go(SCR_GAMES): Exit Sub
    Dim As FamousGame Ptr fp = Famous_Get(famIdx)
    Dim As Long lang = FLang()
    Dim As Long top = App_TopBar()
    Dim As Long m = Ui_S(16)
    Dim As Long qi = QuestionPending()
    Dim As Long guessing = IIf(GuessPending() AndAlso qi < 0, 1, 0)
    ' autoplay (pauses at questions and guess points)
    If famAuto Then
        gUi.anim = 1
        If qi >= 0 OrElse guessing OrElse famAt >= famN Then
            famAuto = 0
        ElseIf gNow >= famNextAt Then
            Dim As ChMove am = famG.nodes(famNode(famAt + 1)).mv
            Bv_Animate(famBv, am, gNow)
            FamStep(1)
            Audio_Play(SND_MOVE)
            Dim As Double sp(0 To 3) = {3.0, 1.8, 1.0, 0.5}
            famNextAt = gNow + sp(famSpeed)
        End If
    End If
    ' board
    Dim As Long bs = gCv.h - top - 2 * m - Ui_S(60)
    If bs > gCv.w * 50 \ 100 Then bs = gCv.w * 50 \ 100
    bs = ((bs - Ui_S(12)) \ 8) * 8
    famBv.x = Ui_MirX(m + Ui_S(6), bs, 0, gCv.w)
    famBv.y = top + m + Ui_S(6)
    famBv.size = bs
    famBv.showCoords = gSet.showCoords
    famBv.showLegal = gSet.showLegal
    famBv.autoQueen = 0
    Dim As ChPos Ptr cp = @famG.nodes(famNode(famAt)).pos
    famBv.interactive = guessing
    famBv.sideMask = IIf(cp->side = CLR_WHITE, 1, 2)
    Bv_ClearMarks(famBv)
    If guessing AndAlso famHint Then
        Dim As ChMove gm0 = famG.nodes(famNode(famAt + 1)).mv
        Bv_AddMark(famBv, gm0.from, &hA0E3C02B, 1)
    End If
    Dim As ChMove um
    Dim As ChPos shown = *cp
    If Bv_Frame(famBv, shown, um, gNow) AndAlso CBool(guessing <> 0) Then
        Dim As ChMove gm = famG.nodes(famNode(famAt + 1)).mv
        If Mv_ToUCI(um) = Mv_ToUCI(gm) Then
            GuessResolve(IIf(famTries = 0 AndAlso famHint = 0, 1, 0.5), Utf8_Encode(&h2714) & " " & TrF("fam.guess.right", "`" & famG.nodes(famNode(famAt + 1)).san & "`"), 1)
        Else
            famTries += 1
            If famTries >= 3 Then
                GuessResolve(0, Utf8_Encode(&h2716) & " " & TrF("fam.guess.shown", "`" & famG.nodes(famNode(famAt + 1)).san & "`"), 2)
            Else
                famFeedback = Utf8_Encode(&h2716) & " " & TrF("fam.guess.wrong", "`" & Mv_ToSAN(*cp, um) & "`", Str(3 - famTries))
                famFbKind = 2
                Audio_Play(SND_MISTAKE)
            End If
        End If
    End If
    ' navigation under the board (the move order is never mirrored)
    Dim As Long ny = famBv.y + bs + Ui_S(12), nbw = Ui_S(54), nbh = Ui_S(38)
    ' the row stays within the board's width (the board is on the right in Hebrew)
    Dim As Long aw = Ui_S(120)
    If aw > bs \ 4 Then aw = bs \ 4
    If 4 * (nbw + Ui_S(6)) + Ui_S(10) + aw > bs Then nbw = (bs - aw - Ui_S(10)) \ 4 - Ui_S(6)
    Dim As Long nx = famBv.x
    Dim As String nl(0 To 3) = {"|<", "<", ">", ">|"}
    For k As Long = 0 To 3
        Dim As Long en1 = IIf(guessing <> 0 AndAlso k >= 2, 0, 1)
        If qi >= 0 AndAlso k >= 2 Then en1 = 0
        If Ui_Button("fam.nav" & k, nx + k * (nbw + Ui_S(6)), ny, nbw, nbh, Bidi_Iso(nl(k)), BTN_NORMAL, en1) Then
            famAuto = 0
            Select Case k
            Case 0: FamStep(-famAt)
            Case 1: FamStep(-1)
            Case 2: FamStep(1)
            Case 3
                ' in guess mode the end is reached step by step
                If famGuess Then
                    While famAt < famN AndAlso Not GuessPending() AndAlso QuestionPending() < 0
                        FamStep(1)
                    Wend
                Else
                    FamStep(famN - famAt)
                End If
            End Select
        End If
    Next
    If guessing = 0 AndAlso qi < 0 Then
        If Ui_KeyPressed(KEY_RIGHT) Then famAuto = 0: FamStep(1)
        If Ui_KeyPressed(KEY_LEFT) Then famAuto = 0: FamStep(-1)
    End If
    Dim As Long ax = nx + 4 * (nbw + Ui_S(6)) + Ui_S(10)
    If Ui_Button("fam.auto", ax, ny, aw, nbh, IIf(famAuto, Tr("fam.pause"), Tr("fam.autoplay")), IIf(famAuto, BTN_SELECTED, BTN_NORMAL), IIf(famAt < famN, 1, 0), Tr("tip.famauto")) Then
        famAuto = 1 - famAuto
        famNextAt = gNow + 0.3
    End If
    Dim As Long sw = famBv.x + bs - (ax + aw + Ui_S(10))
    If sw > Ui_S(120) Then
        Ui_Choice("fam.speed", ax + aw + Ui_S(10), ny, sw, nbh, "", Tr("fam.speed.0") & "|" & Tr("fam.speed.1") & "|" & Tr("fam.speed.2") & "|" & Tr("fam.speed.3"), famSpeed)
    End If

    ' panel
    Dim As Long pxL = m + Ui_S(6) + bs + Ui_S(26)
    Dim As Long pw = gCv.w - pxL - m
    Dim As Long px = Ui_MirX(pxL, pw, 0, gCv.w), py = top + m
    Dim As Long ph = gCv.h - top - 2 * m
    Ui_Panel(px, py, pw, ph)
    Dim As Long ix = px + Ui_S(16), iw = pw - Ui_S(32)
    Dim As Long y = py + Ui_S(10)
    Ui_Label(ix, y, iw, Ui_S(32), fp->title(lang), FS_LARGE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    y += Ui_S(34)
    Ui_Label(ix, y, iw, Ui_S(22), Bidi_Iso(fp->white & " - " & fp->black) & "   " & Bidi_Iso(Left(fp->date, 4) & "   " & fp->result), FS_SMALL, gTheme.textDim)
    y += Ui_S(24)
    If famGuess Then
        Ui_Label(ix, y, iw, Ui_S(22), TrF("fam.guess.score", Bidi_Iso(Str(CLng(famPoints * 10) / 10)), Bidi_Iso(Str(famPointsN)), Bidi_Iso(Str(fp->guessN))), FS_SMALL, gTheme.accent)
        y += Ui_S(24)
    End If
    Dim As Long bh = Ui_S(38), bgap = Ui_S(8)
    Dim As Long btnY = py + ph - Ui_S(12) - bh
    ' moves (compact grid) at the bottom of the panel
    Dim As Long rowH = Ui_S(22), cellW = Ui_S(92)
    Dim As Long perRow = iw \ cellW
    If perRow < 2 Then perRow = 2
    Dim As Long rows = (famN + perRow - 1) \ perRow
    Dim As Long gridH = rows * rowH
    If gridH > Ui_S(150) Then gridH = Ui_S(150)
    Dim As Long gridY = btnY - Ui_S(10) - gridH
    ' commentary area (scrolls)
    Dim As Long areaY = y + Ui_S(4), areaH = gridY - Ui_S(10) - areaY
    Static As Long contentH
    Dim As Long off = Ui_ScrollBegin("fam.text", px + 2, areaY, pw - 4, areaH, contentH)
    Dim As Long ty = areaY - off
    If famAt = 0 Then
        ty += Ui_TextBlock(ix, ty, iw, fp->intro(lang), FS_BODY, gTheme.text) + Ui_S(8)
        If fp->srcnote(lang) <> "" Then ty += Ui_TextBlock(ix, ty, iw, Utf8_Encode(&h2139) & " " & fp->srcnote(lang), FS_SMALL, gTheme.textDim) + Ui_S(8)
        If famGuess Then ty += Ui_TextBlock(ix, ty, iw, Tr("fam.guess.intro"), FS_SMALL, gTheme.accent) + Ui_S(8)
    Else
        Dim As String lbl = Famous_Label(famG, famNode(famAt))
        Dim As ChPos Ptr pp = @famG.nodes(famG.nodes(famNode(famAt)).parent).pos
        Dim As String mvTxt = pp->fullmove & IIf(pp->side = CLR_WHITE, ".", "...") & famG.nodes(famNode(famAt)).san
        Ui_Label(ix, ty, iw, Ui_S(28), "`" & mvTxt & "`", FS_LARGE, gTheme.text, ALIGN_START, FACE_BOLD)
        ty += Ui_S(32)
        Dim As String nt = Famous_Note(famIdx, lbl, lang)
        If nt <> "" Then ty += Ui_TextBlock(ix, ty, iw, nt, FS_BODY, gTheme.text) + Ui_S(10)
        If famAt = famN Then
            ty += Ui_TextBlock(ix, ty, iw, TrF("fam.end", Bidi_Iso(fp->result)), FS_BODY, gTheme.textDim) + Ui_S(8)
            If famGuess AndAlso famPointsN > 0 Then
                FamRecord()
                ty += Ui_TextBlock(ix, ty, iw, TrF("fam.guess.final", Bidi_Iso(Str(CLng(famPoints * 10) / 10)), Bidi_Iso(Str(famPointsN)), Bidi_Iso(CLng(famPoints * 100 / famPointsN) & "%")), FS_BODY, gTheme.good) + Ui_S(8)
            End If
        End If
    End If
    ' critical-position question before the next move
    If qi >= 0 Then
        Dim As String qt = Utf8_Encode(&h2753) & " " & Famous_Text(fp->qText(), qi, lang)
        ty += Ui_TextBlock(ix, ty, iw, qt, FS_BODY, gTheme.accent) + Ui_S(8)
        Dim As String opts = Famous_Text(fp->qOpts(), qi, lang) & "|"
        Dim As Long k = 1, a = 1
        While a <= Len(opts)
            Dim As Long b = InStr(a, opts, "|")
            Dim As String o = Trim(Mid(opts, a, b - a))
            a = b + 1
            If o = "" Then Continue While
            If Ui_Button("fam.q" & k, ix, ty, iw, Ui_S(38), o, BTN_NORMAL) Then
                Dim As String ex = Famous_Text(fp->qExplain(), qi, lang)
                If k = fp->qAnswer(qi) Then
                    famFeedback = Utf8_Encode(&h2714) & " " & Tr("les.correct") & " " & ex: famFbKind = 1
                    Audio_Play(SND_SUCCESS)
                Else
                    famFeedback = Utf8_Encode(&h2716) & " " & Tr("fam.q.wrong") & " " & ex: famFbKind = 2
                    Audio_Play(SND_MISTAKE)
                End If
                famAnswered &= NextLbl() & "|"
            End If
            ty += Ui_S(44)
            k += 1
        Wend
    ElseIf guessing Then
        Dim As String gp = Utf8_Encode(&h265F) & " " & TrF("fam.guess.prompt", Side_Name(cp->side))
        If famHint Then gp &= " " & Famous_Text(fp->guessHint(), Famous_GuessIdx(famIdx, NextLbl()), lang)
        ty += Ui_TextBlock(ix, ty, iw, gp, FS_BODY, gTheme.accent) + Ui_S(8)
    End If
    If famFeedback <> "" Then
        Dim As Long fh = Ui_TextHeight(famFeedback, FS_BODY, iw - Ui_S(24))
        Dim As ULong fcol = IIf(famFbKind = 1, gTheme.good, IIf(famFbKind = 2, gTheme.danger, gTheme.accent))
        Cv_FillRoundRect(gCv, ix, ty, iw, fh + Ui_S(16), Ui_S(8), Col_Mix(gTheme.panel, fcol, 0.12))
        Cv_FillRoundRect(gCv, IIf(gUi.rtl, ix + iw - Ui_S(6), ix), ty, Ui_S(6), fh + Ui_S(16), Ui_S(3), fcol)
        Ui_TextBlock(ix + Ui_S(14), ty + Ui_S(8), iw - Ui_S(28), famFeedback, FS_BODY, gTheme.text)
        ty += fh + Ui_S(26)
    End If
    contentH = ty + off - areaY
    Ui_ScrollEnd()
    ' move grid (LTR order); click to jump (not past an open guess in guess mode)
    Static As Long gridC
    Dim As Long goff = Ui_ScrollBegin("fam.grid", px + 2, gridY, pw - 4, gridH, gridC)
    For i As Long = 1 To famN
        Dim As Long cxx = ix + ((i - 1) Mod perRow) * cellW
        Dim As Long cyy = gridY - goff + ((i - 1) \ perRow) * rowH
        Dim As Long nd = famNode(i)
        Dim As ChPos Ptr pp = @famG.nodes(famG.nodes(nd).parent).pos
        Dim As String t = IIf(pp->side = CLR_WHITE, pp->fullmove & "." , "") & famG.nodes(nd).san
        ' in guess mode later moves stay hidden
        Dim As Long hidden = IIf(famGuess <> 0 AndAlso i > famAt, 1, 0)
        If hidden Then t = IIf(pp->side = CLR_WHITE, pp->fullmove & ". ?", "?")
        Dim As Long hov = IIf(hidden = 0 AndAlso Ui_Hover(cxx, cyy, cellW - 4, rowH - 2), 1, 0)
        If i = famAt OrElse hov Then Cv_FillRoundRect(gCv, cxx, cyy, cellW - 4, rowH - 2, Ui_S(4), IIf(i = famAt, gTheme.accent, gTheme.buttonHover))
        Txt_DrawBox(gCv, cxx + Ui_S(4), cyy, cellW - Ui_S(8), rowH - 2, t, FACE_REGULAR, Ui_FS(FS_SMALL), IIf(i = famAt, gTheme.accentText, IIf(Famous_Note(famIdx, Famous_Label(famG, nd), 0) <> "", gTheme.text, gTheme.textDim)), ALIGN_LEFT, 0)
        If hov Then
            gUi.cursor = CURSOR_HAND
            If gIn.mPressed Then famAuto = 0: FamStep(i - famAt)
        End If
    Next
    gridC = rows * rowH
    Ui_ScrollEnd()
    ' buttons: hint / show (guess mode), explore, back
    Dim As Long cw = (iw - 2 * bgap) \ 3
    If guessing Then
        If famHint = 0 Then
            If Ui_Button("fam.hint", Ui_MirX(ix, cw, ix, iw), btnY, cw, bh, Tr("les.hint"), BTN_NORMAL) Then famHint = 1
        Else
            If Ui_Button("fam.show", Ui_MirX(ix, cw, ix, iw), btnY, cw, bh, Tr("fam.showmove"), BTN_NORMAL) Then GuessResolve(0, TrF("fam.guess.shown", "`" & famG.nodes(famNode(famAt + 1)).san & "`"), 3)
        End If
    End If
    If Ui_Button("fam.explore", Ui_MirX(ix + cw + bgap, cw, ix, iw), btnY, cw, bh, Tr("fam.explore"), BTN_NORMAL, IIf(guessing, 0, 1), Tr("tip.famexplore")) Then
        famAuto = 0
        Play_StartNew(PM_ANALYSIS, "")
        Game_CopyFrom(gPlay.g, famG)
        ' in guess mode the rest of the game stays hidden
        If famGuess Then Game_TruncateAfter(gPlay.g, famNode(famAt))
        gPlay.names(0) = fp->white: gPlay.names(1) = fp->black
        Game_GoTo(gPlay.g, famNode(famAt))
        Play_SyncLastMove()
        famReturn = 1
        App_Go(SCR_PLAY)
    End If
    If Ui_Button("fam.back2", Ui_MirX(ix + 2 * (cw + bgap), cw, ix, iw), btnY, cw, bh, Tr("fam.tolist"), BTN_NORMAL) OrElse Ui_KeyPressed(KEY_ESC) Then
        famAuto = 0
        App_Go(SCR_GAMES)
    End If
End Sub
