' app_common.bas - globals and helpers shared by all screens (included by chessteacher.bas)

Dim Shared As Canvas gCv
Dim Shared As InputState gIn
Dim Shared As Long gScreen = SCR_MENU, gPrevScreen = SCR_MENU
Dim Shared As Long gQuitReq, gHeadless
Dim Shared As String gSettingsFile
Dim Shared As PlayState gPlay
Dim Shared As Double gNow

Function App_Rtl() As Long
    Return IIf(I18n_IsRTL(), 1, 0)
End Function

Sub App_ApplySettings()
    I18n_SetLang(gSet.lang)
    Theme_Apply(gSet.style, gSet.theme, gSet.boardPal)
    Txt_SetAccent(gTheme.notation)
    Pieces_SetSet(gSet.pieceSet)
    Audio_Apply(gSet.soundOn, gSet.soundVol, gSet.musicOn, gSet.musicVol)
    If Not gHeadless Then Plat_SetTitle(Tr("app.title"))
End Sub

Sub App_SaveSettings()
    If gHeadless Then Exit Sub
    If Not Settings_Save(gSettingsFile) Then Ui_Toast(Tr("err.savesettings"), TOAST_BAD)
End Sub

Sub App_SetLang(ByVal lang As Long)
    gSet.lang = lang
    I18n_SetLang(lang)
    If Not gHeadless Then Plat_SetTitle(Tr("app.title"))
    App_SaveSettings()
End Sub

Sub App_Go(ByVal scr As Long)
    If scr <> gScreen Then gPrevScreen = gScreen
    gScreen = scr
    Ui_SetFocus("")
End Sub

Sub App_Background()
    Cv_VGradient(gCv, 0, 0, gCv.w, gCv.h, gTheme.bgTop, gTheme.bgBottom)
    ' a faint chequered band at the bottom gives a quiet chess atmosphere
    Dim As Long sq = Ui_S(22)
    If sq < 8 Then sq = 8
    Dim As ULong tint = Col_Alpha(gTheme.text, 10)
    Dim As Long y0 = gCv.h - sq * 2
    For r As Long = 0 To 1
        For c As Long = 0 To gCv.w \ sq + 1
            If ((r + c) And 1) = 0 Then Cv_FillRect(gCv, c * sq, y0 + r * sq, sq, sq, tint)
        Next
    Next
End Sub

' Converts SAN to figurine notation (piece symbol instead of letter) if enabled.
Function San_Show(ByRef san As String) As String
    If gSet.figurines = 0 OrElse Len(san) = 0 Then Return san
    Dim As Long cp = 0
    Select Case san[0]
    Case Asc("K"): cp = &h265A
    Case Asc("Q"): cp = &h265B
    Case Asc("R"): cp = &h265C
    Case Asc("B"): cp = &h265D
    Case Asc("N"): cp = &h265E
    End Select
    Dim As String s = san
    If cp Then s = Utf8_Encode(cp) & Mid(san, 2)
    Dim As Long q = InStr(s, "=")
    If q > 0 AndAlso q < Len(s) Then
        Select Case s[q]
        Case Asc("Q"): s = Left(s, q) & Utf8_Encode(&h265B) & Mid(s, q + 2)
        Case Asc("R"): s = Left(s, q) & Utf8_Encode(&h265C) & Mid(s, q + 2)
        Case Asc("B"): s = Left(s, q) & Utf8_Encode(&h265D) & Mid(s, q + 2)
        Case Asc("N"): s = Left(s, q) & Utf8_Encode(&h265E) & Mid(s, q + 2)
        End Select
    End If
    Return s
End Function

' Notation inside translated text is marked with backticks so it stays left-to-right.
Function Nota(ByRef s As String) As String
    Return "`" & s & "`"
End Function

Function Side_Name(ByVal clr As Long) As String
    Return IIf(clr = CLR_WHITE, Tr("side.white"), Tr("side.black"))
End Function

' Result text for a finished game, e.g. "Checkmate - White wins (1-0)"
Function Result_Text(ByRef g As ChGame) As String
    If g.term = TERM_NONE Then Return ""
    Dim As String who
    Select Case g.result
    Case "1-0": who = Tr("result.whitewins")
    Case "0-1": who = Tr("result.blackwins")
    Case Else: who = Tr("result.draw")
    End Select
    Return Tr(Term_Key(g.term)) & " " & Utf8_Encode(&h2014) & " " & who & " " & Nota(g.result)
End Function

' Top bar; returns the y coordinate below it.
Function App_TopBar() As Long
    Dim As Long h = Ui_S(54)
    Cv_FillRect(gCv, 0, 0, gCv.w, h, Col_Alpha(gTheme.panel, 235))
    Cv_FillRect(gCv, 0, h - 1, gCv.w, 1, gTheme.border)
    Dim As Long m = Ui_S(14)
    ' title with a small king glyph
    Dim As String title = Utf8_Encode(&h265A) & "  " & Tr("app.title")
    Dim As Long tw = Txt_Width(title, FACE_BOLD, Ui_FS(FS_LARGE)) + Ui_S(10)
    Ui_Label(Ui_MirX(m, tw, 0, gCv.w), 0, tw, h, title, FS_LARGE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    ' buttons from the end side
    Dim As Long bh = Ui_S(36), by = (h - bh) \ 2
    Dim As Long x = gCv.w - m
    ' the button names the other language in that language ("English" / "עברית")
    Dim As String langLabel = TrL("lang.selfname", IIf(gSet.lang = LANG_HE, LANG_EN, LANG_HE))
    Dim As Long bw = Txt_Width(langLabel, FACE_BOLD, Ui_FS(FS_BODY)) + Ui_S(40)
    x -= bw
    If Ui_Button("top.lang", Ui_MirX(x, bw, 0, gCv.w), by, bw, bh, langLabel, BTN_PRIMARY, 1, Tr("tip.language")) Then
        App_SetLang(IIf(gSet.lang = LANG_HE, LANG_EN, LANG_HE))
    End If
    Dim As String lbls(0 To 2) = {Tr("top.fullscreen"), Tr("top.settings"), Tr("top.home")}
    Dim As String tips(0 To 2) = {Tr("tip.fullscreen"), Tr("tip.settings"), Tr("tip.home")}
    For i As Long = 0 To 2
        If i = 2 AndAlso gScreen = SCR_MENU Then Exit For
        If i = 1 AndAlso gScreen = SCR_SETTINGS Then Continue For
        If i = 0 AndAlso Plat_IsFullscreen() Then lbls(0) = Tr("top.windowed")
        Dim As Long w1 = Txt_Width(lbls(i), FACE_REGULAR, Ui_FS(FS_BODY)) + Ui_S(30)
        x -= w1 + Ui_S(8)
        If Ui_Button("top." & i, Ui_MirX(x, w1, 0, gCv.w), by, w1, bh, lbls(i), BTN_NORMAL, 1, tips(i)) Then
            Select Case i
            Case 0
                gSet.fullscreen = IIf(Plat_IsFullscreen(), 0, 1)
                Plat_SetFullscreen(gSet.fullscreen)
                App_SaveSettings()
            Case 1: App_Go(SCR_SETTINGS)
            Case 2: App_Go(SCR_MENU)
            End Select
        End If
    Next
    Return h
End Function

' ---- autosave of the current game ----

Function Play_Serialize(ByRef ps As PlayState) As String
    Game_SetTag(ps.g, "White", IIf(ps.names(0) = "", "?", ps.names(0)))
    Game_SetTag(ps.g, "Black", IIf(ps.names(1) = "", "?", ps.names(1)))
    Game_SetTag(ps.g, "CTMode", Str(ps.mode))
    If ps.mode = PM_ENGINE Then
        Game_SetTag(ps.g, "CTHuman", Str(ps.humanSide))
        Game_SetTag(ps.g, "CTLevel", Str(ps.level))
        Game_SetTag(ps.g, "CTAssist", Str(ps.assist))
        Game_SetTag(ps.g, "CTProfile", ps.profile)
        Game_SetTag(ps.g, "CTTour", ps.tourId)
        Game_SetTag(ps.g, "CTTourGame", IIf(ps.tourId <> "", Str(ps.tourGame), ""))
    End If
    Game_SetTag(ps.g, "CTFlip", Str(ps.bv.flipped))
    Game_SetTag(ps.g, "CTPly", Str(Game_Ply(ps.g, ps.g.cur)))
    Game_SetTag(ps.g, "CTMain", IIf(Game_IsMainline(ps.g, ps.g.cur), "1", "0"))
    If ps.clock.enabled Then
        Game_SetTag(ps.g, "CTClock", ps.clock.baseMs & " " & ps.clock.incMs & " " & ps.clock.remain(0) & " " & ps.clock.remain(1))
    Else
        Game_SetTag(ps.g, "CTClock", "")
    End If
    Return Pgn_Export(ps.g)
End Function

Function Play_Deserialize(ByRef ps As PlayState, ByRef pgnText As String, ByRef errMsg As String) As Boolean
    Dim As ChGame tmp
    If Not Pgn_ParseOne(pgnText, tmp, errMsg) Then Return False
    Game_CopyFrom(ps.g, tmp)
    ps.mode = ValInt(Game_GetTag(ps.g, "CTMode"))
    If ps.mode < 0 OrElse ps.mode > PM_ENGINE Then ps.mode = PM_LOCAL
    ps.humanSide = ValInt(Game_GetTag(ps.g, "CTHuman")) And 1
    ps.level = ValInt(Game_GetTag(ps.g, "CTLevel"))
    If ps.level < 1 OrElse ps.level > OPP_LEVELS Then ps.level = 3
    ps.assist = ValInt(Game_GetTag(ps.g, "CTAssist"))
    If ps.assist < 0 OrElse ps.assist > ASSIST_TOURNAMENT Then ps.assist = ASSIST_HINTS
    ps.profile = Game_GetTag(ps.g, "CTProfile")
    ps.style = 0
    If ps.profile <> "" AndAlso Prof_Find(ps.profile) >= 0 Then ps.style = Prof_Get(Prof_Find(ps.profile))->style
    ps.tourId = Game_GetTag(ps.g, "CTTour")
    ps.tourGame = ValInt(Game_GetTag(ps.g, "CTTourGame"))
    ps.tutPhase = TP_IDLE: ps.tutNotesNode = -1: ps.tutHintNode = -1: ps.tutAskSq = -1
    ps.engPhase = 0: ps.engSearching = 0: ps.engMove = "": ps.anaSearching = 0: ps.anaConfigured = 0
    ps.names(0) = Game_GetTag(ps.g, "White"): If ps.names(0) = "?" Then ps.names(0) = ""
    ps.names(1) = Game_GetTag(ps.g, "Black"): If ps.names(1) = "?" Then ps.names(1) = ""
    Bv_Init(ps.bv)
    ps.bv.flipped = ValInt(Game_GetTag(ps.g, "CTFlip"))
    Dim As String ck = Game_GetTag(ps.g, "CTClock")
    Clock_Setup(ps.clock, 0, 0)
    If ck <> "" Then
        Dim As Long a = ValInt(ck), sp1 = InStr(ck, " ")
        Dim As Long sp2 = InStr(sp1 + 1, ck, " "), sp3 = InStr(sp2 + 1, ck, " ")
        If sp1 > 0 AndAlso sp2 > 0 AndAlso sp3 > 0 Then
            Clock_Setup(ps.clock, a, ValInt(Mid(ck, sp1 + 1)))
            ps.clock.remain(0) = ValLng(Mid(ck, sp2 + 1))
            ps.clock.remain(1) = ValLng(Mid(ck, sp3 + 1))
        End If
    End If
    ' return to the saved move
    Game_GoTo(ps.g, Game_MainlineEnd(ps.g))
    Dim As Long ply = ValInt(Game_GetTag(ps.g, "CTPly"))
    If Game_GetTag(ps.g, "CTPly") <> "" AndAlso Game_GetTag(ps.g, "CTMain") = "1" Then
        Game_GoStart(ps.g)
        For i As Long = 1 To ply
            If Not Game_Forward(ps.g) Then Exit For
        Next
    End If
    ps.dlg = DLG_NONE
    ps.overShown = IIf(ps.g.term <> TERM_NONE, 1, 0)
    ps.active = 1
    ps.followCur = 1
    If ps.g.cur > 0 Then Bv_SetLastMove(ps.bv, ps.g.nodes(ps.g.cur).mv.from, ps.g.nodes(ps.g.cur).mv.dest)
    Return True
End Function

Function Autosave_Path() As String
    Return Path_Join(App_DataDir(), "autosave.pgn")
End Function

Sub Play_Autosave()
    If gHeadless OrElse gPlay.active = 0 Then Exit Sub
    If Not Store_WriteChecked(Autosave_Path(), Play_Serialize(gPlay)) Then Log_Msg("autosave failed")
End Sub

Function Autosave_Exists() As Boolean
    Dim As String c
    Return Store_ReadChecked(Autosave_Path(), c) >= 0
End Function
