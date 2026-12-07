' scr_online.bas - live online play on the Beginner Chess server (included by chessteacher.bas):
' lobby (connection, login, quick match, players online, challenges), the online game, profile with
' match history, leaderboard. The protocol client is online.bas (GUI-free); the server is the only
' authority for online games, and src/rules.bas checks every move before it is sent.
' Online_Pump runs every frame on every screen, so games and challenges are never missed.

Const OD_NONE = 0
Const OD_GUEST = 1
Const OD_LOGIN = 2
Const OD_REGISTER = 3
Const OD_SERVER = 4
Const OD_RESIGN = 5
Const OD_DELETE = 6
Const OD_CHALLENGE = 7

Const OM_INFO = 0
Const OM_GOOD = 1
Const OM_BAD = 2

Type OnlineUi
    msg As String            ' message shown on the online screens (already translated)
    msgKind As Long
    msgAt As Double
    wantGuest As Long        ' log in as guest as soon as the server greets us
    subscribed As Long       ' receiving lobby updates
    dlg As Long
    fNick As String          ' dialog fields
    fUser As String
    fPass As String
    fPass2 As String
    fServer As String
    fErr As String           ' error shown in the open dialog (translated)
    fRemember As Long
    remember As Long         ' keep the token of the login that is on its way
    ratedIdx As Long         ' 0 = casual, 1 = rated
    chId As String           ' challenge shown in OD_CHALLENGE
    profileName As String    ' "" = own profile
    histOffset As Long
    ' game screen
    gameId As String
    g As ChGame              ' the game as the server confirmed it (+ our move on its way)
    bv As BoardView
    pending As String        ' our move sent, not yet confirmed (UCI)
    basePly As Long          ' server ply the pending move was played on
    endHandled As Long
End Type

Dim Shared As OnlineUi gOl

' canned server messages for the screenshots: 'a' -> "a"
Private Function J_(ByRef s As String) As String
    Dim As String r = s
    For k As Long = 0 To Len(r) - 1
        If r[k] = 39 Then r[k] = 34
    Next
    Return r
End Function

Dim Shared As Long olMinutes(0 To 4) = {3, 5, 10, 15, 30}
Dim Shared As Long olIncs(0 To 3) = {0, 2, 5, 10}

Private Sub Ol_Msg(ByRef text As String, ByVal kind As Long = OM_INFO)
    gOl.msg = text
    gOl.msgKind = kind
    gOl.msgAt = gNow
End Sub

Private Function Ol_Host() As String
    Dim As String h = Online_ServerHost()
    If h = "" Then
        Dim As Boolean sec
        Dim As String pth, ek
        Dim As Long prt
        If Not Net_ParseUrl(gSet.onlineServer, sec, h, prt, pth, ek) Then h = "?"
    End If
    Return h
End Function

Private Function Ol_StatusText() As String
    Return TrF(Online_StatusKey(), Ol_Host())
End Function

Private Function Ol_TokenId() As String
    Return "online:" & Ol_Host()
End Function

Private Function Ol_Mins() As Long
    Return olMinutes(gSet.onlineMinIdx)
End Function

Private Function Ol_Inc() As Long
    Return olIncs(gSet.onlineIncIdx)
End Function

Private Function Ol_TimeText(ByVal minutes As Long, ByVal inc As Long) As String
    Return Bidi_Iso(minutes & "+" & inc)
End Function

Private Function Ol_Opp() As String
    Return IIf(Online_Game()->myColor = "w", "b", "w")
End Function

Private Function Ol_NameOf(ByRef colour As String) As String
    Dim As OnlineGame Ptr g = Online_Game()
    Return IIf(colour = "w", g->whiteName, g->blackName)
End Function

' Translation key for a server error (the English server text only goes to the log).
Private Function Ol_ErrKey(ByRef ev As OnlineEvent) As String
    Dim As String c = ev.code, t = ev.requestType
    Select Case t
    Case "login_guest"
        If c = "conflict" Then Return "ol.err.nickused"
        If c = "bad_message" Then Return "ol.err.nickbad"
        If c = "unavailable" Then Return "ol.err.noguests"
    Case "login"
        If c = "forbidden" Then Return "ol.err.badlogin"
    Case "register"
        If c = "conflict" Then Return "ol.err.nametaken"
        If c = "bad_message" Then Return "ol.err.badaccount"
        If c = "unavailable" Then Return "ol.err.noregister"
    Case "delete_account"
        If c = "forbidden" Then Return "ol.err.badpassword"
        If c = "conflict" Then Return "ol.err.ingame"
    Case "resume"
        If c = "not_authenticated" Then Return "ol.err.expired"
    Case "challenge"
        If c = "not_found" Then Return "ol.err.notonline"
        If c = "conflict" Then Return "ol.err.busy"
        If c = "forbidden" Then Return "ol.err.ratedaccounts"
    Case "challenge_accept"
        If c = "not_found" OrElse c = "conflict" Then Return "ol.err.challengegone"
    Case "matchmaking_join"
        If c = "forbidden" Then Return "ol.err.ratedaccounts"
        If c = "conflict" Then Return "ol.err.already"
    Case "move"
        If c = "illegal_move" Then Return "ol.err.illegal"
        If c = "conflict" OrElse c = "not_your_turn" Then Return "ol.err.resynced"
    Case "claim_abandonment"
        If c = "conflict" Then Return "ol.err.tooearly"
    End Select
    Select Case c
    Case "rate_limited": Return "ol.err.ratelimited"
    Case "unavailable": Return "ol.err.unavailable"
    Case "not_authenticated": Return "ol.err.notloggedin"
    Case "internal_error": Return "ol.err.server"
    Case "game_over": Return ""
    End Select
    Return "ol.err.generic"
End Function

' "You won", "You lost", "Draw", "Game cancelled" and the reason
Private Function Ol_ResultTitle() As String
    Dim As OnlineGame Ptr g = Online_Game()
    If g->status = "aborted" Then Return Tr("ol.res.aborted")
    If g->result = "1/2-1/2" Then Return Tr("ol.res.draw")
    If (g->result = "1-0") = (g->myColor = "w") Then Return Tr("ol.res.win")
    Return Tr("ol.res.loss")
End Function

Private Function Ol_TermText(ByRef t As String) As String
    Dim As String k = "ol.term." & t
    If I18n_Has(k, gSet.lang) Then Return Tr(k)
    Return t
End Function

' ---- the local copy of the game (ChGame built from the server's moves) ----

Private Sub Ol_LastMoveMark()
    Dim As ChGame Ptr g = @gOl.g
    If g->cur > 0 Then
        Bv_SetLastMove(gOl.bv, g->nodes(g->cur).mv.from, g->nodes(g->cur).mv.dest)
    Else
        Bv_SetLastMove(gOl.bv, -1, -1)
    End If
End Sub

Private Sub Ol_Rebuild()
    Dim As OnlineGame Ptr og = Online_Game()
    Game_Init(gOl.g, og->initialFen)
    For k As Long = 0 To og->ply - 1
        Dim As ChMove m
        If Not Mv_FromUCI(*Game_Pos(gOl.g), og->moves(k), m) Then
            Log_Msg("online: server move " & og->moves(k) & " not legal locally at ply " & k)
            Exit For
        End If
        Game_AddMoveMain(gOl.g, m)
    Next
    Game_GoTo(gOl.g, Game_MainlineEnd(gOl.g))
    gOl.pending = ""
    gOl.basePly = og->ply
    Ol_LastMoveMark()
End Sub

' Brings the board up to date with the server's game.
Private Sub Ol_Sync()
    Dim As OnlineGame Ptr og = Online_Game()
    If Not og->active Then Exit Sub
    If og->gameId <> gOl.gameId Then
        gOl.gameId = og->gameId
        Bv_Init(gOl.bv)
        gOl.bv.flipped = IIf(og->myColor = "b", 1, 0)
        gOl.endHandled = 0
        Ol_Rebuild()
        Exit Sub
    End If
    Dim As Long localPly = Game_Ply(gOl.g, Game_MainlineEnd(gOl.g))
    If gOl.pending <> "" Then
        If og->ply = gOl.basePly Then Exit Sub                 ' still on its way
        If og->ply = gOl.basePly + 1 AndAlso og->moves(og->ply - 1) = gOl.pending Then
            gOl.pending = ""                                   ' our move confirmed (already shown)
            gOl.basePly = og->ply
            Exit Sub
        End If
        Ol_Rebuild()
        Exit Sub
    End If
    If og->ply = localPly Then Exit Sub
    If og->ply = localPly + 1 Then
        ' the opponent's move: animate it
        Dim As ChMove m
        Dim As ChPos before = *Game_Pos(gOl.g)
        If Mv_FromUCI(before, og->moves(og->ply - 1), m) Then
            Game_AddMoveMain(gOl.g, m)
            gOl.basePly = og->ply
            If gSet.animate Then Bv_Animate(gOl.bv, m, gNow)
            Play_MoveSound(m, *Game_Pos(gOl.g))
            Ol_LastMoveMark()
            Exit Sub
        End If
    End If
    Ol_Rebuild()
End Sub

' Archive a finished game (like games against the computer) so it can be reported on later.
Private Sub Ol_RecordGame()
    Dim As OnlineGame Ptr og = Online_Game()
    If og->status <> "finished" OrElse og->ply < 2 Then Exit Sub
    Dim As ChGame rg
    Game_CopyFrom(rg, gOl.g)
    Game_GoTo(rg, Game_MainlineEnd(rg))
    Dim As Long mySide = IIf(og->myColor = "w", CLR_WHITE, CLR_BLACK)
    If rg.term = TERM_NONE Then
        Dim As Long loser = IIf(og->result = "1-0", CLR_BLACK, CLR_WHITE)
        Select Case og->termination
        Case "resignation": Game_SetResult(rg, TERM_RESIGN, loser)
        Case "timeout": Game_SetResult(rg, TERM_TIMEOUT, loser)
        Case "timeout_vs_insufficient_material": Game_SetResult(rg, TERM_TIMEOUT_DRAW, -1)
        Case "agreement": Game_SetResult(rg, TERM_AGREED, -1)
        Case "threefold_repetition": Game_SetResult(rg, TERM_REP3, -1)
        Case "fifty_moves": Game_SetResult(rg, TERM_FIFTY, -1)
        Case "abandoned": Game_SetResult(rg, IIf(og->result = "1/2-1/2", TERM_AGREED, TERM_ABANDONED), IIf(og->result = "1/2-1/2", -1, loser))
        Case Else
            Game_CheckAutoEnd(rg)
            If rg.term = TERM_NONE Then Game_SetResult(rg, IIf(og->result = "1/2-1/2", TERM_AGREED, TERM_ABANDONED), IIf(og->result = "1/2-1/2", -1, loser))
        End Select
    End If
    Game_SetTag(rg, "Event", "Online game (" & Ol_Host() & ")")
    Game_SetTag(rg, "Site", Ol_Host())
    Dim As String d = Date
    Game_SetTag(rg, "Date", Mid(d, 7, 4) & "." & Left(d, 2) & "." & Mid(d, 4, 2))
    Game_SetTag(rg, "White", og->whiteName)
    Game_SetTag(rg, "Black", og->blackName)
    Game_SetTag(rg, "TimeControl", (og->initialSec) & "+" & og->incrementSec)
    If og->whiteRating >= 0 Then Game_SetTag(rg, "WhiteElo", Str(og->whiteRating))
    If og->blackRating >= 0 Then Game_SetTag(rg, "BlackElo", Str(og->blackRating))
    Game_SetTag(rg, "Result", og->result)
    rg.result = og->result
    Dim As String fn = NowStamp() & "_online.pgn"
    Game_SetTag(rg, "CTRecorded", "1")
    Game_SetTag(rg, "CTArchive", fn)
    Game_SetTag(rg, "CTPlayerSide", Str(mySide))
    If Not Store_WriteAtomic(Path_Join(Path_Join(App_DataDir(), "games"), fn), Pgn_Export(rg)) Then fn = ""
    Dim As String res
    If og->result = "1/2-1/2" Then
        res = "draw"
    ElseIf (og->result = "1-0") = (og->myColor = "w") Then
        res = "win"
    Else
        res = "loss"
    End If
    ' "online <colour> <opponent>": not counted for the training rating (that is for computer games)
    Hist_Add("game", "online " & IIf(mySide = CLR_WHITE, "white", "black") & " " & Ol_NameOf(Ol_Opp()), res, fn)
    Hist_Save()
    Game_CopyFrom(gOl.g, rg)
End Sub

' ---- login helpers ----

Private Sub Ol_TryResume()
    If gHeadless Then Exit Sub
    Dim As String tok
    If Key_LoadSecure(Ol_TokenId(), tok) AndAlso tok <> "" Then
        Online_Resume(tok)
        Ol_Msg(Tr("ol.msg.loggingin"))
    End If
End Sub

Private Sub Ol_ForgetToken()
    If gHeadless Then Exit Sub
    Key_DeleteSecure(Ol_TokenId())
End Sub

Private Sub Ol_OpenGuest()
    gOl.fNick = gSet.onlineNick
    gOl.fErr = ""
    gOl.dlg = OD_GUEST
    Ui_SetFocus("ol.f.nick")
End Sub

Private Sub Ol_StartGuest()
    If Not Online_ValidNickname(gSet.onlineNick) Then Ol_OpenGuest(): Exit Sub
    If Online_Status() = OL_READY Then
        Online_LoginGuest(gSet.onlineNick)
        Ol_Msg(Tr("ol.msg.loggingin"))
    Else
        gOl.wantGuest = 1
    End If
End Sub

Sub Online_Enter()
    gOl.msg = ""
    Dim As Long st = Online_Status()
    If st = OL_OFFLINE OrElse st = OL_LOST Then
        Online_SetClient("ChessTeacher", APP_VERSION)
        Dim As String ek
        If Not Online_Connect(gSet.onlineServer, ek) Then
            Ol_Msg(Tr(ek), OM_BAD)
            Log_Msg("online: connect failed: " & ek & " " & Net_LibraryInfo())
        End If
        gOl.subscribed = 0
    End If
    App_Go(SCR_ONLINE)
End Sub

Sub Online_ShowProfile(ByRef username As String)
    gOl.profileName = username
    gOl.histOffset = 0
    Online_Profile()->valid = False
    Online_RequestProfile(username)
    If username = "" Then Online_RequestHistory(0)
    App_Go(SCR_ONLINEPROFILE)
End Sub

Private Function Ol_GameRunning() As Boolean
    Dim As OnlineGame Ptr g = Online_Game()
    Return g->active AndAlso g->status = "active"
End Function

Private Function Ol_OnOnlineScreen() As Boolean
    Return gScreen = SCR_ONLINE OrElse gScreen = SCR_ONLINEPROFILE OrElse gScreen = SCR_ONLINELEADERS
End Function

' ---- event pump: every frame, every screen ----

Sub Online_Pump()
    Dim As Long st = Online_Status()
    If st = OL_OFFLINE AndAlso Not Online_Game()->active Then Exit Sub
    Online_Update(Timer)
    Dim As OnlineEvent ev
    Dim As OnlineGame Ptr g = Online_Game()
    Do While Online_NextEvent(ev)
        Select Case ev.kind
        Case "welcome"
            gOl.subscribed = 0
            If gOl.wantGuest Then
                gOl.wantGuest = 0
                Ol_StartGuest()
            ElseIf Not Online_LoggedIn() Then
                Ol_TryResume()
            End If
        Case "logged_in"
            If Online_MyKind() = "account" Then
                gSet.onlineUser = Online_MyName()
                App_SaveSettings()
                If gOl.remember AndAlso Not gHeadless Then
                    If Not Key_StoreSecure(Ol_TokenId(), Online_SessionToken()) Then Ui_Toast(Tr("ol.msg.noremember"), TOAST_BAD)
                End If
            End If
            gOl.remember = 0
            If Not Ol_GameRunning() Then
                Ol_Msg(TrF("ol.msg.welcome", Online_MyName()), OM_GOOD)
                Online_LobbySubscribe()
                gOl.subscribed = 1
            End If
        Case "matchmaking_found"
            Ui_Toast(Tr("ol.msg.found"), TOAST_GOOD)
        Case "game_started"
            Audio_Play(SND_GAMEEND)
            If gOl.subscribed Then Online_LobbyUnsubscribe(): gOl.subscribed = 0
            gOl.gameId = ""
            gOl.dlg = OD_NONE
            Ol_Sync()
            Ol_Msg(TrF(IIf(g->myColor = "w", "ol.msg.startw", "ol.msg.startb"), Ol_NameOf(Ol_Opp())), OM_GOOD)
            App_Go(SCR_ONLINEGAME)
        Case "game_resumed"
            If gOl.subscribed Then Online_LobbyUnsubscribe(): gOl.subscribed = 0
            Ol_Sync()
            If g->status = "active" Then
                Ol_Msg(Tr("ol.msg.back"), OM_GOOD)
                App_Go(SCR_ONLINEGAME)
            End If
        Case "reconnecting"
            Ol_Msg(Tr("ol.st.reconnecting"), OM_BAD)
        Case "opponent_disconnected"
            Ol_Msg(TrF("ol.msg.oppaway", Ol_NameOf(Ol_Opp())))
        Case "opponent_reconnected"
            Ol_Msg(TrF("ol.msg.oppback", Ol_NameOf(Ol_Opp())), OM_GOOD)
        Case "rating_update"
            If g->myBefore >= 0 Then
                Dim As Long delta = g->myAfter - g->myBefore
                Ui_Toast(TrF("ol.msg.rating", Bidi_Iso(g->myBefore & " " & Utf8_Encode(&h2192) & " " & g->myAfter), Bidi_Iso(IIf(delta >= 0, "+", "") & delta)), TOAST_GOOD)
            End If
        Case "challenge_received"
            Audio_Play(SND_CHECK)
        Case "challenge_sent"
            Ol_Msg(Tr("ol.msg.chsent"))
        Case "challenge_declined"
            Ol_Msg(Tr("ol.msg.chdeclined"))
        Case "challenge_expired"
            Ol_Msg(Tr("ol.msg.chexpired"))
        Case "challenge_cancelled"
            Dim As JsonDoc cd
            Dim As String why
            If Json_Parse(ev.text, cd) Then why = Json_GetStr(cd, 0, "reason")
            Ol_Msg(Tr(IIf(why = "busy", "ol.msg.chbusy", IIf(why = "left", "ol.msg.chleft", "ol.msg.chcancelled"))))
        Case "draw_offered"
            Audio_Play(SND_CLICK)
            Ol_Msg(TrF("ol.msg.drawoffered", Ol_NameOf(Ol_Opp())))
        Case "draw_declined"
            Ol_Msg(TrF("ol.msg.drawdeclined", Ol_NameOf(Ol_Opp())))
        Case "game_over"
            Ol_Sync()
        Case "logged_out"
            gOl.subscribed = 0
            Ol_Msg(Tr("ol.msg.loggedout"))
        Case "account_deleted"
            Ol_ForgetToken()
            gOl.subscribed = 0
            Ol_Msg(Tr("ol.msg.deleted"))
            If gScreen = SCR_ONLINEPROFILE Then App_Go(SCR_ONLINE)
        Case "session_replaced"
            gOl.subscribed = 0
            Ol_Msg(Tr("net.close.replaced"), OM_BAD)
        Case "game_record"
            Dim As JsonDoc d
            If Json_Parse(ev.text, d) Then
                Dim As String pgnText = Json_GetStr(d, Json_Get(d, 0, "game"), "pgn")
                Dim As ChGame rg
                Dim As String perr
                If pgnText <> "" AndAlso Pgn_ParseOne(pgnText, rg, perr) Then
                    Play_StartNew(PM_ANALYSIS, "")
                    Game_CopyFrom(gPlay.g, rg)
                    Game_GoStart(gPlay.g)
                    Play_SyncLastMove()
                    App_Go(SCR_PLAY)
                Else
                    Ol_Msg(Tr("ol.msg.noreplay"), OM_BAD)
                End If
            End If
        Case "error"
            Dim As String k = Ol_ErrKey(ev)
            Log_Msg("online: " & ev.requestType & " error " & ev.code & ": " & ev.message)
            Select Case ev.requestType
            Case "login_guest"
                Ol_OpenGuest()
                gOl.fErr = Tr(k)
            Case "resume"
                Ol_ForgetToken()
                Ol_Msg(Tr(k))
            Case "login"
                gOl.dlg = OD_LOGIN: gOl.fErr = Tr(k): gOl.fPass = ""
            Case "register"
                gOl.dlg = OD_REGISTER: gOl.fErr = Tr(k): gOl.fPass = "": gOl.fPass2 = ""
            Case "delete_account"
                gOl.dlg = OD_DELETE: gOl.fErr = Tr(k): gOl.fPass = ""
            Case "move"
                gOl.pending = ""
                Ol_Rebuild()
                If k <> "" Then Ol_Msg(Tr(k), IIf(ev.code = "illegal_move", OM_BAD, OM_INFO))
            Case Else
                If k <> "" Then Ol_Msg(Tr(k), OM_BAD)
            End Select
        Case "request_timeout"
            If ev.requestType = "move" Then
                ' safe to send again: the server never plays a move twice
                If gOl.pending <> "" Then Online_SendMove(gOl.pending)
            ElseIf ev.requestType <> "ping" Then
                Ol_Msg(Tr("net.err.timeout"), OM_BAD)
            End If
        Case "server_shutdown", "server_notice"
            Log_Msg("online: " & ev.kind & ": " & ev.message)
            Ol_Msg(Tr("net.close.restart"), OM_BAD)
        Case "connection_lost", "connection_closed"
            gOl.subscribed = 0
            gOl.wantGuest = 0
            If ev.message <> "" Then Log_Msg("online: connection ended: " & ev.key & " (" & ev.message & ")")
            Ol_Msg(TrF(ev.key, Ol_Host()), OM_BAD)
            If gScreen = SCR_ONLINEGAME AndAlso g->status = "active" Then Audio_Play(SND_ILLEGAL)
        End Select
    Loop
    ' an incoming challenge is offered on the online screens (never over a running game)
    If gOl.dlg = OD_CHALLENGE Then
        Dim As Long still = 0
        For ci As Long = 0 To Online_IncomingCount() - 1
            If Online_Incoming(ci)->challengeId = gOl.chId Then still = 1
        Next
        If still = 0 OrElse Not Ol_OnOnlineScreen() Then gOl.dlg = OD_NONE
    ElseIf CBool(gOl.dlg = OD_NONE) AndAlso Ol_OnOnlineScreen() AndAlso CBool(Online_IncomingCount() > 0) AndAlso Not Ol_GameRunning() Then
        gOl.chId = Online_Incoming(0)->challengeId
        gOl.dlg = OD_CHALLENGE
    End If
    If g->active Then
        Ol_Sync()
        ' result sound and archive once per game
        If g->status <> "active" AndAlso gOl.endHandled = 0 AndAlso g->gameId = gOl.gameId Then
            gOl.endHandled = 1
            Audio_Play(SND_GAMEEND)
            If Not gHeadless Then Ol_RecordGame()
        End If
        If g->status = "active" Then gUi.anim = 1           ' smooth clocks
    End If
    st = Online_Status()
    If CBool(st = OL_CONNECTING OrElse st = OL_HANDSHAKE OrElse st = OL_RECONNECTING) OrElse Online_Waiting() Then gUi.anim = 1
End Sub

' ---- shared drawing ----

Private Sub Ol_StatusDot(ByVal x As Long, ByVal y As Long, ByVal r As Long)
    Dim As ULong c
    Select Case Online_Status()
    Case OL_READY: c = gTheme.good
    Case OL_CONNECTING, OL_HANDSHAKE, OL_RECONNECTING: c = gTheme.accent
    Case Else: c = gTheme.danger
    End Select
    Cv_FillCircle(gCv, x, y, r, c)
End Sub

Private Function Ol_MsgColor() As ULong
    Select Case gOl.msgKind
    Case OM_GOOD: Return gTheme.good
    Case OM_BAD: Return gTheme.danger
    End Select
    Return gTheme.text
End Function

Private Function Ol_MsgFresh(ByVal seconds As Double) As Boolean
    Return gOl.msg <> "" AndAlso gNow - gOl.msgAt < seconds
End Function

' A player's name that opens the profile: start-aligned like the other names, link colour,
' hand cursor and underline on hover. Returns True when clicked.
Private Function Ol_NameLink(ByRef id As String, ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByRef nm As String, ByRef tip As String) As Boolean
    Dim As Long hov = IIf(Ui_Hover(x, y, w, h), 1, 0)
    Dim As String t = Bidi_Iso(nm)
    Ui_Label(x, y, w, h, t, FS_BODY, gTheme.accent, ALIGN_START)
    If hov Then
        gUi.cursor = CURSOR_HAND
        Ui_Tip(id, tip)
        Dim As Long tw = Txt_Width(t, FACE_REGULAR, Ui_FS(FS_BODY))
        If tw > w Then tw = w
        Dim As Long ux = IIf(gUi.rtl, x + w - tw, x)
        Cv_FillRect(gCv, ux, y + h \ 2 + Ui_FS(FS_BODY) \ 2 + Ui_S(2), tw, Ui_S(1.5), gTheme.accent)
        If gUi.ist->mPressed Then gUi.mouseUsed = 1: Return True
    End If
    Return False
End Function

' A small section heading inside a panel; returns its height.
Private Function Ol_Heading(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByRef t As String) As Long
    Ui_Label(x, y, w, Ui_S(30), t, FS_LARGE, gTheme.titleText, ALIGN_START, FACE_BOLD)
    Return Ui_S(34)
End Function

' ---- dialogs ----

Private Sub Ol_Dialogs()
    Dim As Long bh = Ui_S(42), fh = Ui_S(40)
    Select Case gOl.dlg
    Case OD_GUEST
        Dim As Long th = Ui_TextHeight(Tr("ol.guest.text"), FS_BODY, Ui_S(560))
        Dim As URect r = Ui_DialogBegin(Ui_S(620), Ui_S(196) + th + IIf(gOl.fErr <> "", Ui_S(34), 0), Tr("ol.guest.title"))
        Dim As Long y = r.y
        y += Ui_TextBlock(r.x, y, r.w, Tr("ol.guest.text"), FS_BODY, gTheme.textDim) + Ui_S(10)
        Dim As Long fr = Ui_TextField("ol.f.nick", r.x, y, r.w, fh, gOl.fNick, Tr("ol.guest.hint"), 0, 16)
        y += fh + Ui_S(8)
        If gOl.fErr <> "" Then Ui_TextBlock(r.x, y, r.w, gOl.fErr, FS_BODY, gTheme.danger)
        Dim As Long bw = (r.w - Ui_S(12)) \ 2
        If Ui_Button("ol.guest.ok", Ui_MirX(r.x, bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("ol.guest.ok"), BTN_PRIMARY) OrElse fr = 2 Then
            Dim As String nick = Trim(gOl.fNick)
            If Online_ValidNickname(nick) Then
                gSet.onlineNick = nick
                App_SaveSettings()
                gOl.dlg = OD_NONE
                Ol_StartGuest()
            Else
                gOl.fErr = Tr("ol.err.nickbad")
            End If
        End If
        If Ui_Button("ol.dlg.cancel", Ui_MirX(r.x + bw + Ui_S(12), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("dlg.cancel")) OrElse Ui_KeyPressed(KEY_ESC) Then gOl.dlg = OD_NONE
    Case OD_LOGIN, OD_REGISTER
        Dim As Long isReg = IIf(gOl.dlg = OD_REGISTER, 1, 0)
        Dim As String intro = Tr(IIf(isReg, "ol.reg.text", "ol.login.text"))
        Dim As Long th = Ui_TextHeight(intro, FS_BODY, Ui_S(600))
        Dim As Long rows = IIf(isReg, 3, 2)
        Dim As URect r = Ui_DialogBegin(Ui_S(660), Ui_S(186) + th + rows * (fh + Ui_S(10)) + IIf(gOl.fErr <> "", Ui_S(34), 0), Tr(IIf(isReg, "ol.reg.title", "ol.login.title")))
        Dim As Long y = r.y
        y += Ui_TextBlock(r.x, y, r.w, intro, FS_BODY, gTheme.textDim) + Ui_S(10)
        Dim As Long lw = r.w * 36 \ 100
        Dim As Long fx = Ui_MirX(r.x + lw, r.w - lw, r.x, r.w)
        Ui_Label(Ui_MirX(r.x, lw - Ui_S(8), r.x, r.w), y, lw - Ui_S(8), fh, Tr("ol.f.user"), FS_BODY, gTheme.text)
        Dim As Long f1 = Ui_TextField("ol.f.user", fx, y, r.w - lw, fh, gOl.fUser, "", 0, 16)
        y += fh + Ui_S(10)
        Ui_Label(Ui_MirX(r.x, lw - Ui_S(8), r.x, r.w), y, lw - Ui_S(8), fh, Tr("ol.f.pass"), FS_BODY, gTheme.text)
        Dim As Long f2 = Ui_TextField("ol.f.pass", fx, y, r.w - lw, fh, gOl.fPass, "", 1, 128)
        y += fh + Ui_S(10)
        Dim As Long f3 = 0
        If isReg Then
            Ui_Label(Ui_MirX(r.x, lw - Ui_S(8), r.x, r.w), y, lw - Ui_S(8), fh, Tr("ol.f.pass2"), FS_BODY, gTheme.text)
            f3 = Ui_TextField("ol.f.pass2", fx, y, r.w - lw, fh, gOl.fPass2, "", 1, 128)
            y += fh + Ui_S(10)
        End If
        If Key_SecureAvailable() OrElse CBool(gHeadless <> 0) Then
            Ui_Check("ol.f.remember", r.x, y, r.w, Ui_S(34), Tr("ol.f.remember"), gOl.fRemember, Tr("tip.ol.remember"))
        Else
            Ui_Label(r.x, y, r.w, Ui_S(34), Tr("ol.f.noremember"), FS_SMALL, gTheme.textDim)
            gOl.fRemember = 0
        End If
        y += Ui_S(40)
        If gOl.fErr <> "" Then Ui_TextBlock(r.x, y, r.w, gOl.fErr, FS_BODY, gTheme.danger)
        Dim As Long bw = (r.w - Ui_S(12)) \ 2
        If f1 = 2 Then Ui_SetFocus("ol.f.pass")
        If f2 = 2 AndAlso isReg Then Ui_SetFocus("ol.f.pass2")
        If Ui_Button("ol.cred.ok", Ui_MirX(r.x, bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr(IIf(isReg, "ol.reg.ok", "ol.login.ok")), BTN_PRIMARY) OrElse CBool((f2 = 2 AndAlso isReg = 0) OrElse f3 = 2) Then
            Dim As String u = Trim(gOl.fUser)
            If Not Online_ValidUsername(u) Then
                gOl.fErr = Tr("ol.err.badaccount")
            ElseIf isReg AndAlso Len(gOl.fPass) < 8 Then
                gOl.fErr = Tr("ol.err.shortpass")
            ElseIf isReg AndAlso LCase(gOl.fPass) = LCase(u) Then
                gOl.fErr = Tr("ol.err.passname")
            ElseIf isReg AndAlso gOl.fPass <> gOl.fPass2 Then
                gOl.fErr = Tr("ol.err.passdiffer")
                gOl.fPass2 = ""
            ElseIf gOl.fPass = "" Then
                gOl.fErr = Tr("ol.err.nopass")
            Else
                gOl.remember = gOl.fRemember
                If isReg Then Online_Register(u, gOl.fPass) Else Online_Login(u, gOl.fPass)
                ' the password is not kept anywhere
                gOl.fPass = "": gOl.fPass2 = ""
                gOl.dlg = OD_NONE
                Ol_Msg(Tr(IIf(isReg, "ol.msg.creating", "ol.msg.loggingin")))
            End If
        End If
        If Ui_Button("ol.dlg.cancel", Ui_MirX(r.x + bw + Ui_S(12), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("dlg.cancel")) OrElse Ui_KeyPressed(KEY_ESC) Then
            gOl.dlg = OD_NONE
            gOl.fPass = "": gOl.fPass2 = ""
        End If
    Case OD_SERVER
        Dim As String intro = TrF("ol.server.text", ONLINE_DEFAULT_SERVER)
        Dim As Long th = Ui_TextHeight(intro, FS_BODY, Ui_S(640))
        Dim As URect r = Ui_DialogBegin(Ui_S(700), Ui_S(196) + th + IIf(gOl.fErr <> "", Ui_S(34), 0), Tr("ol.server.title"))
        Dim As Long y = r.y
        y += Ui_TextBlock(r.x, y, r.w, intro, FS_BODY, gTheme.textDim) + Ui_S(10)
        Dim As Long fr = Ui_TextField("ol.f.server", r.x, y, r.w, fh, gOl.fServer, "wss://", 0, 256)
        y += fh + Ui_S(8)
        If gOl.fErr <> "" Then Ui_TextBlock(r.x, y, r.w, gOl.fErr, FS_BODY, gTheme.danger)
        Dim As Long bw = (r.w - Ui_S(24)) \ 3
        Dim As Long which = -1
        If Ui_Button("ol.server.ok", Ui_MirX(r.x, bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("ol.server.ok"), BTN_PRIMARY) OrElse fr = 2 Then which = 0
        If Ui_Button("ol.server.def", Ui_MirX(r.x + bw + Ui_S(12), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("ol.server.default")) Then which = 1
        If Ui_Button("ol.dlg.cancel", Ui_MirX(r.x + 2 * (bw + Ui_S(12)), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("dlg.cancel")) OrElse Ui_KeyPressed(KEY_ESC) Then gOl.dlg = OD_NONE
        If which >= 0 Then
            Dim As String url = IIf(which = 1, ONLINE_DEFAULT_SERVER, Trim(gOl.fServer))
            Dim As Boolean sec
            Dim As String hst, pth, ek
            Dim As Long prt
            If Net_ParseUrl(url, sec, hst, prt, pth, ek) Then
                gSet.onlineServer = url
                App_SaveSettings()
                gOl.dlg = OD_NONE
                Online_Disconnect()
                Online_Enter()
            Else
                gOl.fErr = Tr(ek)
            End If
        End If
    Case OD_RESIGN
        Dim As URect r = Ui_DialogBegin(Ui_S(520), Ui_S(220), Tr("dlg.resign.title"))
        Ui_TextBlock(r.x, r.y, r.w, Tr("ol.resign.text"), FS_BODY, gTheme.text)
        Dim As Long bw = (r.w - Ui_S(12)) \ 2
        If Ui_Button("ol.resign.yes", Ui_MirX(r.x, bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("dlg.resign.yes"), BTN_DANGER) Then
            Online_Resign()
            gOl.dlg = OD_NONE
        End If
        If Ui_Button("ol.dlg.cancel", Ui_MirX(r.x + bw + Ui_S(12), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("ol.resign.no")) OrElse Ui_KeyPressed(KEY_ESC) Then gOl.dlg = OD_NONE
    Case OD_DELETE
        Dim As String intro = TrF("ol.delete.text", Online_MyName())
        Dim As Long th = Ui_TextHeight(intro, FS_BODY, Ui_S(560))
        Dim As URect r = Ui_DialogBegin(Ui_S(620), Ui_S(196) + th + IIf(gOl.fErr <> "", Ui_S(34), 0), Tr("ol.delete.title"))
        Dim As Long y = r.y
        y += Ui_TextBlock(r.x, y, r.w, intro, FS_BODY, gTheme.text) + Ui_S(10)
        Dim As Long fr = Ui_TextField("ol.f.delpass", r.x, y, r.w, fh, gOl.fPass, Tr("ol.f.pass"), 1, 128)
        y += fh + Ui_S(8)
        If gOl.fErr <> "" Then Ui_TextBlock(r.x, y, r.w, gOl.fErr, FS_BODY, gTheme.danger)
        Dim As Long bw = (r.w - Ui_S(12)) \ 2
        If Ui_Button("ol.delete.ok", Ui_MirX(r.x, bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("ol.delete.ok"), BTN_DANGER, IIf(gOl.fPass <> "", 1, 0)) OrElse CBool(fr = 2 AndAlso gOl.fPass <> "") Then
            Online_DeleteAccount(gOl.fPass)
            gOl.fPass = ""
            gOl.dlg = OD_NONE
        End If
        If Ui_Button("ol.dlg.cancel", Ui_MirX(r.x + bw + Ui_S(12), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("dlg.cancel")) OrElse Ui_KeyPressed(KEY_ESC) Then gOl.dlg = OD_NONE: gOl.fPass = ""
    Case OD_CHALLENGE
        Dim As OnlineChallenge Ptr ch = 0
        For ci As Long = 0 To Online_IncomingCount() - 1
            If Online_Incoming(ci)->challengeId = gOl.chId Then ch = Online_Incoming(ci)
        Next
        If ch = 0 Then gOl.dlg = OD_NONE: Exit Sub
        Dim As String who = ch->playerName & IIf(ch->rating >= 0, " (" & ch->rating & ")", "")
        Dim As String t = TrF(IIf(ch->rated, "ol.ch.textrated", "ol.ch.text"), Bidi_Iso(who), Ol_TimeText(ch->minutes, ch->increment))
        Dim As Long th = Ui_TextHeight(t, FS_BODY, Ui_S(540))
        Dim As URect r = Ui_DialogBegin(Ui_S(600), Ui_S(170) + th, Tr("ol.ch.title"))
        Ui_TextBlock(r.x, r.y, r.w, t, FS_BODY, gTheme.text)
        Dim As Long bw = (r.w - Ui_S(12)) \ 2
        If Ui_Button("ol.ch.accept", Ui_MirX(r.x, bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("ol.ch.accept"), BTN_PRIMARY) Then
            Online_ChallengeAccept(gOl.chId)
            gOl.dlg = OD_NONE
        End If
        If Ui_Button("ol.ch.decline", Ui_MirX(r.x + bw + Ui_S(12), bw, r.x, r.w), r.y + r.h - bh, bw, bh, Tr("ol.ch.decline")) OrElse Ui_KeyPressed(KEY_ESC) Then
            Online_ChallengeDecline(gOl.chId)
            gOl.dlg = OD_NONE
        End If
    End Select
End Sub

' ---- lobby ----

Sub OnlineLobby_Frame()
    If gOl.dlg <> OD_NONE Then Ui_Block(1)
    Dim As Long top = App_TopBar()
    Dim As Long st = Online_Status()
    Dim As Long ready = IIf(st = OL_READY, 1, 0)
    Dim As Long logged = IIf(Online_LoggedIn(), 1, 0)
    Dim As Long m = Ui_S(16)
    Dim As Long availH = gCv.h - top - 2 * m
    ' start side: connection, player and quick match; end side: players online
    Dim As Long lw = gCv.w * 46 \ 100
    If lw > Ui_S(620) Then lw = Ui_S(620)
    Dim As Long px = Ui_MirX(m, lw, 0, gCv.w), py = top + m
    Ui_Panel(px, py, lw, availH)
    Dim As Long ix = px + Ui_S(18), iw = lw - Ui_S(36)
    Static As Long leftH
    Dim As Long off = Ui_ScrollBegin("ol.left", px + 2, py + 2, lw - 4, availH - 4, leftH)
    Dim As Long y = py + Ui_S(14) - off
    Dim As Long bh = Ui_S(38), gap = Ui_S(10)
    ' connection
    y += Ol_Heading(ix, y, iw, Tr("ol.server"))
    Dim As Long dotR = Ui_S(7)
    Ol_StatusDot(IIf(gUi.rtl, ix + iw - dotR, ix + dotR), y + Ui_S(13), dotR)
    Dim As String stt = Ol_StatusText()
    Dim As Long sth = Ui_TextBlock(Ui_MirX(ix + Ui_S(24), iw - Ui_S(24), ix, iw), y, iw - Ui_S(24), stt, FS_BODY, IIf(st = OL_LOST, gTheme.danger, gTheme.text))
    y += sth + Ui_S(4)
    Ui_Label(ix, y, iw, Ui_S(24), Bidi_Iso(gSet.onlineServer), FS_SMALL, gTheme.textDim, ALIGN_START, FACE_MONO)
    y += Ui_S(30)
    Dim As Long b2 = (iw - gap) \ 2
    If st = OL_OFFLINE OrElse st = OL_LOST Then
        If Ui_Button("ol.connect", Ui_MirX(ix, b2, ix, iw), y, b2, bh, Tr("ol.connect"), BTN_PRIMARY, 1, Tr("tip.ol.connect")) Then Online_Enter()
    ElseIf Ui_Button("ol.disconnect", Ui_MirX(ix, b2, ix, iw), y, b2, bh, Tr("ol.disconnect"), BTN_NORMAL, 1, Tr("tip.ol.disconnect")) Then
        Online_Disconnect()
        gOl.subscribed = 0
        Ol_Msg(Tr("ol.st.offline"))
    End If
    If Ui_Button("ol.serverbtn", Ui_MirX(ix + b2 + gap, b2, ix, iw), y, b2, bh, Tr("ol.serveraddr"), BTN_NORMAL, 1, Tr("tip.ol.server")) Then
        gOl.fServer = gSet.onlineServer: gOl.fErr = "": gOl.dlg = OD_SERVER
        Ui_SetFocus("ol.f.server")
    End If
    y += bh + Ui_S(18)
    ' the player
    y += Ol_Heading(ix, y, iw, Tr("ol.you"))
    Dim As Long b3 = (iw - 2 * gap) \ 3
    If logged Then
        Dim As Long isAcc = IIf(Online_MyKind() = "account", 1, 0)
        Dim As String who = TrF("ol.playingas", Bidi_Iso(Online_MyName()))
        If isAcc Then who &= "  " & TrF("ol.ratingis", Bidi_Iso(Online_MyRating() & IIf(Online_MyProvisional(), "?", "")))
        y += Ui_TextBlock(ix, y, iw, who, FS_BODY, gTheme.good, ALIGN_START, FACE_BOLD) + Ui_S(4)
        y += Ui_TextBlock(ix, y, iw, Tr(IIf(isAcc, "ol.accnote", "ol.guestnote")), FS_SMALL, gTheme.textDim) + Ui_S(8)
        Dim As Long bx = ix
        If isAcc Then
            If Ui_Button("ol.profile", Ui_MirX(bx, b3, ix, iw), y, b3, bh, Tr("ol.myprofile"), BTN_NORMAL, 1, Tr("tip.ol.profile")) Then Online_ShowProfile("")
            bx += b3 + gap
        End If
        If Ui_Button("ol.logout", Ui_MirX(bx, b3, ix, iw), y, b3, bh, Tr("ol.logout"), BTN_NORMAL, IIf(Online_Waiting(), 0, 1), Tr("tip.ol.logout")) Then
            Online_Logout()
            Ol_ForgetToken()
        End If
    Else
        y += Ui_TextBlock(ix, y, iw, Tr("ol.loginnote"), FS_BODY, gTheme.text) + Ui_S(8)
        If Ui_Button("ol.guest", Ui_MirX(ix, b3, ix, iw), y, b3, bh, Tr("ol.guest"), BTN_PRIMARY, IIf(CBool(ready <> 0) AndAlso Online_Feature("guests"), 1, 0), Tr("tip.ol.guest")) Then Ol_OpenGuest()
        If Ui_Button("ol.login", Ui_MirX(ix + b3 + gap, b3, ix, iw), y, b3, bh, Tr("ol.login"), BTN_NORMAL, ready, Tr("tip.ol.login")) Then
            gOl.fUser = gSet.onlineUser: gOl.fPass = "": gOl.fErr = "": gOl.fRemember = 1: gOl.dlg = OD_LOGIN
            Ui_SetFocus(IIf(gOl.fUser = "", "ol.f.user", "ol.f.pass"))
        End If
        If Ui_Button("ol.register", Ui_MirX(ix + 2 * (b3 + gap), b3, ix, iw), y, b3, bh, Tr("ol.register"), BTN_NORMAL, IIf(CBool(ready <> 0) AndAlso Online_Feature("registration"), 1, 0), Tr("tip.ol.register")) Then
            gOl.fUser = "": gOl.fPass = "": gOl.fPass2 = "": gOl.fErr = "": gOl.fRemember = 1: gOl.dlg = OD_REGISTER
            Ui_SetFocus("ol.f.user")
        End If
    End If
    y += bh + Ui_S(18)
    ' quick match
    y += Ol_Heading(ix, y, iw, Tr("ol.quick"))
    Dim As Long canRate = IIf(Online_MyKind() = "account" AndAlso Online_Feature("rated_games"), 1, 0)
    If canRate = 0 Then gOl.ratedIdx = 0
    Dim As Long ch = Ui_S(38)
    Dim As String minOpts, incOpts
    For k As Long = 0 To 4: minOpts &= IIf(k > 0, "|", "") & TrF("ol.minutes", Str(olMinutes(k))): Next
    For k As Long = 0 To 3: incOpts &= IIf(k > 0, "|", "") & IIf(k = 0, Tr("ol.noinc"), TrF("ol.inc", Bidi_Iso("+" & olIncs(k)))): Next
    Dim As Long waiting = IIf(Online_Waiting(), 1, 0)
    If waiting Then Ui_Block(1)
    If Ui_Choice("ol.min", ix, y, iw, ch, Tr("ol.time"), minOpts, gSet.onlineMinIdx, Tr("tip.ol.time")) Then App_SaveSettings()
    y += ch + Ui_S(8)
    If Ui_Choice("ol.inc", ix, y, iw, ch, Tr("ol.bonus"), incOpts, gSet.onlineIncIdx, Tr("tip.ol.bonus")) Then App_SaveSettings()
    y += ch + Ui_S(8)
    If canRate Then
        Ui_Choice("ol.rated", ix, y, iw, ch, Tr("ol.kind"), Tr("ol.casual") & "|" & Tr("ol.rated"), gOl.ratedIdx, Tr("tip.ol.rated"))
        y += ch + Ui_S(8)
    End If
    If waiting AndAlso gOl.dlg = OD_NONE Then Ui_Block(0)
    If waiting Then
        Dim As String dots = Left("...", (Int(gNow * 2) Mod 3) + 1)
        Dim As Long cw = Ui_S(140)
        Ui_Label(Ui_MirX(ix, iw - cw - gap, ix, iw), y, iw - cw - gap, bh + Ui_S(6), Tr("ol.looking") & dots, FS_BODY, gTheme.accent, ALIGN_START, FACE_BOLD)
        If Ui_Button("ol.cancelq", Ui_MirX(ix + iw - cw, cw, ix, iw), y, cw, bh + Ui_S(6), Tr("dlg.cancel"), BTN_NORMAL, 1, Tr("tip.ol.cancelq")) Then Online_CancelMatch()
    ElseIf Ui_Button("ol.find", ix, y, iw, bh + Ui_S(6), Tr("ol.find"), BTN_PRIMARY, logged, IIf(logged, Tr("tip.ol.find"), Tr("tip.ol.loginfirst"))) Then
        Online_QuickMatch(Ol_Mins(), Ol_Inc(), gOl.ratedIdx = 1)
    End If
    y += bh + Ui_S(18)
    ' our open challenge
    Dim As OnlineChallenge Ptr outC = Online_Outgoing()
    If outC->challengeId <> "" AndAlso logged Then
        Dim As Long cw = Ui_S(120)
        Dim As Long cth = Ui_TextBlock(Ui_MirX(ix, iw - cw - gap, ix, iw), y, iw - cw - gap, TrF("ol.chwaiting", Bidi_Iso(outC->playerName)), FS_BODY, gTheme.accent)
        If Ui_Button("ol.chcancel", Ui_MirX(ix + iw - cw, cw, ix, iw), y, cw, bh, Tr("dlg.cancel"), BTN_NORMAL, 1, Tr("tip.ol.chcancel")) Then Online_ChallengeCancel(outC->challengeId)
        y += IIf(cth > bh, cth, bh) + Ui_S(12)
    End If
    ' message or the fair-play and privacy note
    If Ol_MsgFresh(10) Then
        y += Ui_TextBlock(ix, y, iw, gOl.msg, FS_BODY, Ol_MsgColor(), ALIGN_START, FACE_BOLD) + Ui_S(8)
    End If
    y += Ui_TextBlock(ix, y, iw, TrF("ol.note", Ol_Host()), FS_SMALL, gTheme.textDim) + Ui_S(14)
    leftH = y + off - py
    Ui_ScrollEnd()

    ' players online
    Dim As Long rxL = m + lw + Ui_S(16)
    Dim As Long rw = gCv.w - rxL - m
    Dim As Long rx = Ui_MirX(rxL, rw, 0, gCv.w)
    Ui_Panel(rx, py, rw, availH)
    Dim As Long jx = rx + Ui_S(16), jw = rw - Ui_S(32)
    Dim As Long ry = py + Ui_S(14)
    Dim As String title = Tr("ol.players")
    If logged Then title &= " " & Bidi_Iso("(" & Online_LobbyTotal() & ")")
    ry += Ol_Heading(jx, ry, jw, title)
    Dim As Long footH = bh + Ui_S(20)
    Dim As Long listH = py + availH - footH - ry
    If logged = 0 Then
        Ui_TextBlock(jx, ry, jw, Tr("ol.playersnote"), FS_BODY, gTheme.textDim)
    Else
        Dim As Long n = Online_LobbyCount()
        Dim As Long chw = Ui_S(120)
        ' rating and status columns as wide as their longest text; the name gets the rest
        Dim As Long fsS = Ui_FS(FS_SMALL)
        Dim As Long rtw = Txt_Width(Tr("ol.guestlbl"), FACE_REGULAR, fsS)
        If Txt_Width("8888?", FACE_REGULAR, fsS) > rtw Then rtw = Txt_Width("8888?", FACE_REGULAR, fsS)
        rtw += Ui_S(8)
        Dim As Long stw = 0
        For q As Long = 0 To 2
            Dim As String sk = IIf(q = 0, "available", IIf(q = 1, "waiting", "playing"))
            Dim As Long tw = Txt_Width(Tr("ol.status." & sk), FACE_REGULAR, fsS)
            If tw > stw Then stw = tw
        Next
        stw += Ui_S(8)
        Dim As Long nameW = jw - chw - rtw - stw - Ui_S(24)
        ' too narrow (large interface sizes): two lines per player - name, then rating and status
        Dim As Long twoLine = IIf(nameW < Ui_S(150), 1, 0)
        If twoLine Then nameW = jw - chw - Ui_S(8)
        Dim As Long rowH = IIf(twoLine, Ui_S(62), Ui_S(40))
        Dim As Long lineH = IIf(twoLine, Ui_S(34), rowH)
        Dim As Long loff = Ui_ScrollBegin("ol.lobby", rx + 2, ry, rw - 4, listH, n * rowH + Ui_S(8))
        For k As Long = 0 To n - 1
            Dim As OnlineLobbyEntry Ptr e = Online_LobbyEntry(k)
            Dim As Long yy = ry + k * rowH - loff
            If yy + rowH < ry OrElse yy > ry + listH Then Continue For
            If (k Mod 2) = 0 Then Cv_FillRect(gCv, jx - Ui_S(6), yy, jw + Ui_S(12), rowH, Col_Alpha(gTheme.text, 10))
            Dim As Long isMe = IIf(e->playerName = Online_MyName(), 1, 0)
            Dim As String nm = e->playerName & IIf(isMe, " " & Tr("ol.me"), "")
            ' an account's name opens its profile
            If e->kind = "account" AndAlso isMe = 0 Then
                If Ol_NameLink("ol.pl" & k, Ui_MirX(jx + Ui_S(10), nameW - Ui_S(10), jx, jw), yy, nameW - Ui_S(10), lineH, nm, TrF("tip.ol.showprofile", Bidi_Iso(e->playerName))) Then Online_ShowProfile(e->playerName)
            Else
                Ui_Label(Ui_MirX(jx + Ui_S(10), nameW - Ui_S(10), jx, jw), yy, nameW - Ui_S(10), lineH, Bidi_Iso(nm), FS_BODY, IIf(isMe, gTheme.good, gTheme.text), ALIGN_START, IIf(isMe, FACE_BOLD, FACE_REGULAR))
            End If
            Dim As String rt = IIf(e->rating >= 0, Str(e->rating), IIf(e->kind = "guest", Tr("ol.guestlbl"), ""))
            Dim As String stx = Tr("ol.status." & e->status)
            Dim As ULong sc = IIf(e->status = "available", gTheme.good, IIf(e->status = "waiting", gTheme.accent, gTheme.textDim))
            If twoLine Then
                Dim As Long rx2 = jx + Ui_S(10), y2 = yy + lineH - Ui_S(6), h2 = rowH - lineH
                Ui_Label(Ui_MirX(rx2, rtw, jx, jw), y2, rtw, h2, rt, FS_SMALL, gTheme.textDim)
                Dim As Long sw2 = nameW - rtw - Ui_S(18)
                Ui_Label(Ui_MirX(rx2 + rtw + Ui_S(8), sw2, jx, jw), y2, sw2, h2, stx, FS_SMALL, sc)
            Else
                Dim As Long rtx = jx + nameW + Ui_S(8)
                Ui_Label(Ui_MirX(rtx, rtw, jx, jw), yy, rtw, rowH, rt, FS_SMALL, gTheme.textDim)
                Ui_Label(Ui_MirX(rtx + rtw + Ui_S(8), stw, jx, jw), yy, stw, rowH, stx, FS_SMALL, sc)
            End If
            If isMe = 0 AndAlso e->status <> "playing" Then
                Dim As Long ratedCh = IIf(gOl.ratedIdx = 1 AndAlso e->kind = "account", 1, 0)
                If Ui_Button("ol.ch" & k, Ui_MirX(jx + jw - chw, chw, jx, jw), yy + (rowH - Ui_S(32)) \ 2, chw, Ui_S(32), Tr("ol.challenge"), BTN_NORMAL, IIf(outC->challengeId = "" AndAlso waiting = 0, 1, 0), TrF(IIf(ratedCh, "tip.ol.challengerated", "tip.ol.challenge"), Bidi_Iso(e->playerName), Ol_TimeText(Ol_Mins(), Ol_Inc()))) Then
                    Online_Challenge(e->playerName, Ol_Mins(), Ol_Inc(), ratedCh = 1)
                End If
            End If
        Next
        If n <= 1 Then Ui_TextBlock(jx, ry + n * rowH + Ui_S(8) - loff, jw, Tr("ol.nobody"), FS_BODY, gTheme.textDim)
        Ui_ScrollEnd()
    End If
    ' footer: leaderboard, a running game
    Dim As Long fy = py + availH - footH + Ui_S(6)
    Dim As Long fw = (jw - gap) \ 2
    If Ui_Button("ol.leaders", Ui_MirX(jx, fw, jx, jw), fy, fw, bh, Tr("ol.leaderboard"), BTN_NORMAL, logged, Tr("tip.ol.leaderboard")) Then
        Online_RequestLeaderboard(0)
        App_Go(SCR_ONLINELEADERS)
    End If
    If Online_Game()->active Then
        If Ui_Button("ol.togame", Ui_MirX(jx + fw + gap, fw, jx, jw), fy, fw, bh, Tr(IIf(Ol_GameRunning(), "ol.backtogame", "ol.lastgame")), IIf(Ol_GameRunning(), BTN_PRIMARY, BTN_NORMAL), 1) Then App_Go(SCR_ONLINEGAME)
    End If
    If Ui_KeyPressed(KEY_ESC) AndAlso gOl.dlg = OD_NONE Then App_Go(SCR_MENU)
    Ui_Block(0)
    Ol_Dialogs()
End Sub

' ---- game ----

Private Sub Ol_PlayerCard(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByRef colour As String)
    Dim As OnlineGame Ptr og = Online_Game()
    Dim As Long side = IIf(colour = "w", CLR_WHITE, CLR_BLACK)
    Dim As Long toMove = IIf(og->status = "active" AndAlso og->turn = colour, 1, 0)
    Cv_FillRoundRect(gCv, x, y, w, h, Ui_S(8), IIf(toMove, Col_Mix(gTheme.panelAlt, gTheme.accent, 0.12), gTheme.panelAlt))
    If toMove Then Cv_RoundRectOutline(gCv, x, y, w, h, Ui_S(8), Ui_S(2.5), gTheme.accent)
    Dim As Long pad = Ui_S(12)
    Dim As Long isz = h - Ui_S(14)
    Piece_Draw(gCv, MakePiece(side, PC_KING), Ui_MirX(x + pad, isz, x, w), y + (h - isz) \ 2, isz)
    Dim As Long tx = x + pad + isz + Ui_S(10)
    Dim As Long tw = w - (tx - x) - pad
    ' clock (the server's time, counted down locally between messages)
    Dim As LongInt ms = Online_ClockMs(colour, Timer)
    Dim As Long running = IIf(toMove AndAlso og->running = colour, 1, 0)
    Dim As Long clkW = Txt_Width("00:00.0", FACE_MONO, Ui_FS(FS_LARGE)) + Ui_S(20)
    Dim As Long cx = Ui_MirX(x + w - pad - clkW, clkW, x, w)
    Dim As ULong cbg = IIf(running, gTheme.accent, gTheme.inputBg)
    Dim As ULong cfg = IIf(running, gTheme.accentText, gTheme.text)
    If ms < 20000 AndAlso og->status = "active" Then
        cfg = IIf(running, gTheme.accentText, gTheme.danger)
        If running Then cbg = gTheme.danger
    End If
    Cv_FillRoundRect(gCv, cx, y + Ui_S(8), clkW, h - Ui_S(16), Ui_S(6), cbg)
    Txt_DrawBox(gCv, cx, y + Ui_S(8), clkW, h - Ui_S(16), Clock_Format(ms), FACE_MONO, Ui_FS(FS_LARGE), cfg, ALIGN_CENTER, 0)
    tw -= clkW + Ui_S(8)
    Dim As Long isMe = IIf(colour = og->myColor, 1, 0)
    Dim As String nm = Ol_NameOf(colour) & IIf(isMe, " " & Tr("ol.me"), "")
    Ui_Label(Ui_MirX(tx, tw, x, w), y + Ui_S(4), tw, h \ 2, Bidi_Iso(nm), FS_BODY, gTheme.text, ALIGN_START, FACE_BOLD)
    Dim As Long rating = IIf(colour = "w", og->whiteRating, og->blackRating)
    Dim As String info = IIf(rating >= 0, TrF("ol.ratingis", Bidi_Iso(Str(rating))), Tr("ol.guestlbl"))
    If toMove Then info = Utf8_Encode(&h25CF) & " " & Tr("play.tomove") & "   " & info
    If og->opponentAway AndAlso isMe = 0 AndAlso og->status = "active" Then info = Tr("ol.away")
    Ui_Label(Ui_MirX(tx, tw, x, w), y + h \ 2 - Ui_S(2), tw, h \ 2, info, FS_SMALL, IIf(toMove, gTheme.accent, gTheme.textDim))
End Sub

' Moves as numbered pairs (notation is always left-to-right); keeps the end in view.
Private Sub Ol_MoveList(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long)
    Cv_FillRoundRect(gCv, x, y, w, h, Ui_S(8), gTheme.inputBg)
    Cv_RoundRectOutline(gCv, x, y, w, h, Ui_S(8), 1, gTheme.border)
    Dim As ChGame Ptr g = @gOl.g
    Dim As Long fs = Ui_FS(FS_BODY)
    Dim As Long lh = Txt_LineHeight(FACE_REGULAR, fs) + Ui_S(4)
    Dim As Long pad = Ui_S(10)
    Dim As Long n = 0, node = g->nodes(0).firstChild
    Dim As String sans(Any)
    While node >= 0
        ReDim Preserve sans(0 To n)
        sans(n) = g->nodes(node).san
        n += 1
        node = g->nodes(node).firstChild
    Wend
    Dim As Long startNo = g->nodes(0).pos.fullmove
    Dim As Long blackFirst = IIf(g->nodes(0).pos.side = CLR_BLACK, 1, 0)
    Dim As Long rows = (n + blackFirst + 1) \ 2
    Dim As Long visible = (h - 2 * pad) \ lh
    If visible < 1 Then visible = 1
    Dim As Long first = IIf(rows > visible, rows - visible, 0)
    Dim As Long noW = Txt_Width("000.", FACE_REGULAR, fs) + Ui_S(8)
    Dim As Long colW = (w - 2 * pad - noW) \ 2
    If n = 0 Then
        Ui_Label(x + pad, y + pad, w - 2 * pad, lh, Tr("ol.nomoves"), FS_BODY, gTheme.textDim)
        Exit Sub
    End If
    For r As Long = first To rows - 1
        Dim As Long yy = y + pad + (r - first) * lh
        Txt_DrawBox(gCv, x + pad, yy, noW, lh, (startNo + r) & ".", FACE_REGULAR, fs, gTheme.textDim, ALIGN_LEFT, 0)
        For c As Long = 0 To 1
            Dim As Long i = r * 2 + c - blackFirst
            If i < 0 OrElse i >= n Then Continue For
            Dim As Long isLast = IIf(i = n - 1, 1, 0)
            Txt_DrawBox(gCv, x + pad + noW + c * colW, yy, colW, lh, San_Show(sans(i)), IIf(isLast, FACE_BOLD, FACE_REGULAR), fs, IIf(isLast, gTheme.accent, gTheme.text), ALIGN_LEFT, 0)
        Next
    Next
End Sub

Private Function Ol_GameStatusText(ByRef col As ULong) As String
    Dim As OnlineGame Ptr og = Online_Game()
    Dim As Long active = IIf(og->status = "active", 1, 0)
    Dim As Long connected = IIf(Online_Status() = OL_READY, 1, 0)
    Dim As String opp = Ol_Opp(), me = og->myColor
    Dim As Long awaySec = IIf(og->opponentAway, CLng(Timer - og->awaySince), 0)
    col = gTheme.text
    If active AndAlso connected = 0 Then
        col = gTheme.danger
        If Online_Reconnecting() Then Return Tr("ol.g.reconnecting")
        Return TrF("ol.g.lost", Ol_StatusText())
    End If
    If CBool(active <> 0) AndAlso og->opponentAway Then
        col = gTheme.accent
        If awaySec >= og->graceSec Then Return TrF("ol.g.goneclaim", Bidi_Iso(Ol_NameOf(opp)))
        Return TrF("ol.g.waitaway", Bidi_Iso(Ol_NameOf(opp)), Bidi_Iso(Str(og->graceSec - awaySec)))
    End If
    If active = 0 Then
        col = gTheme.accent
        Dim As String s = Ol_ResultTitle() & " " & Utf8_Encode(&h2014) & " " & Ol_TermText(og->termination)
        If og->result <> "" Then s &= " " & Nota(og->result)
        If og->rated AndAlso og->myBefore >= 0 Then
            Dim As Long delta = og->myAfter - og->myBefore
            s &= "  " & TrF("ol.msg.rating", Bidi_Iso(og->myBefore & " " & Utf8_Encode(&h2192) & " " & og->myAfter), Bidi_Iso(IIf(delta >= 0, "+", "") & delta))
        End If
        Return s
    End If
    If og->drawOffer = opp Then col = gTheme.accent: Return TrF("ol.g.drawoffer", Bidi_Iso(Ol_NameOf(opp)))
    If Ol_MsgFresh(6) Then col = Ol_MsgColor(): Return gOl.msg
    If gOl.pending <> "" Then Return Tr("ol.g.sending")
    If og->turn = me Then
        Dim As String s = Tr("ol.g.yourmove")
        If og->inCheck Then s &= " " & Tr("ol.g.check")
        If og->firstMoveMs >= 0 Then s &= " " & TrF("ol.g.firstmove", Bidi_Iso(Str(og->firstMoveMs \ 1000)))
        If og->drawOffer = me Then s &= " " & Tr("ol.g.youoffered")
        Return s
    End If
    Dim As String s = TrF("ol.g.waiting", Bidi_Iso(Ol_NameOf(opp)))
    If og->drawOffer = me Then s &= " " & Tr("ol.g.youoffered")
    Return s
End Function

Sub OnlineGame_Frame()
    Dim As OnlineGame Ptr og = Online_Game()
    If Not og->active Then App_Go(SCR_ONLINE): Exit Sub
    If gOl.gameId <> og->gameId Then Ol_Sync()
    If gOl.dlg <> OD_NONE Then Ui_Block(1)
    Dim As Long top = App_TopBar()
    Dim As Long active = IIf(og->status = "active", 1, 0)
    Dim As Long connected = IIf(Online_Status() = OL_READY, 1, 0)
    Dim As Long myTurn = IIf(active AndAlso og->turn = og->myColor AndAlso gOl.pending = "", 1, 0)
    ' layout like the play screen: board on the start side, panel on the end side
    Dim As Long m = Ui_S(16)
    Dim As Long availH = gCv.h - top - 2 * m - Ui_S(12)
    Dim As Long bs = availH
    If bs > gCv.w * 58 \ 100 Then bs = gCv.w * 58 \ 100
    bs = (bs \ 8) * 8
    Dim As Long bxL = m + Ui_S(6)
    gOl.bv.x = Ui_MirX(bxL, bs, 0, gCv.w)
    gOl.bv.y = top + m + Ui_S(6)
    gOl.bv.size = bs
    gOl.bv.showCoords = gSet.showCoords: gOl.bv.showLast = gSet.showLast
    gOl.bv.showLegal = gSet.showLegal: gOl.bv.showArrows = 0
    gOl.bv.autoQueen = gSet.autoQueen
    gOl.bv.interactive = IIf(myTurn AndAlso connected, 1, 0)
    gOl.bv.sideMask = IIf(og->myColor = "w", 1, 2)
    Bv_ClearMarks(gOl.bv)
    Dim As ChMove um
    Dim As ChPos cur = *Game_Pos(gOl.g)
    If Bv_Frame(gOl.bv, cur, um, gNow) Then
        ' rules.bas decided the move is legal; the server checks it again
        Dim As ChMove lm
        If Pos_FindLegal(cur, um.from, um.dest, um.promo, lm) Then
            Dim As String u = Mv_ToUCI(lm)
            Dim As Long basePly = og->ply
            If Online_SendMove(u) <> "" Then
                gOl.pending = u
                gOl.basePly = basePly
                Game_AddMoveMain(gOl.g, lm)
                If gSet.animate AndAlso gOl.bv.dragging = 0 Then Bv_Animate(gOl.bv, lm, gNow)
                Play_MoveSound(lm, *Game_Pos(gOl.g))
                Ol_LastMoveMark()
            Else
                Ol_Msg(Tr("ol.err.notsent"), OM_BAD)
            End If
        End If
    End If

    ' side panel
    Dim As Long pxL = bxL + bs + Ui_S(24)
    Dim As Long pw = gCv.w - pxL - m
    Dim As Long px = Ui_MirX(pxL, pw, 0, gCv.w)
    Dim As Long py = top + m
    Dim As Long ph = gCv.h - top - 2 * m
    Ui_Panel(px, py, pw, ph)
    Dim As Long ix = px + Ui_S(14), iw = pw - Ui_S(28)
    Dim As Long y = py + Ui_S(12)
    Dim As String badge = Tr("ol.badge") & "  " & Ol_TimeText(og->initialSec \ 60, og->incrementSec) & IIf(og->rated, "  " & Tr("ol.rated"), "")
    Ui_Badge(IIf(gUi.rtl, ix + iw, ix), y, Ui_S(24), badge, gTheme.accent, gTheme.accentText, IIf(gUi.rtl, 1, 0))
    y += Ui_S(32)
    Dim As Long cardH = Ui_S(58)
    Dim As String topCol = IIf(gOl.bv.flipped, "w", "b")
    Ol_PlayerCard(ix, y, iw, cardH, topCol)
    y += cardH + Ui_S(8)
    Dim As ULong stc
    Dim As String stt = Ol_GameStatusText(stc)
    Dim As Long sth = Ui_TextBlock(ix, y, iw, stt, FS_BODY, stc, ALIGN_START, FACE_BOLD)
    y += sth + Ui_S(8)
    ' buttons depend on the situation
    Dim As Long bh = Ui_S(38), bgap = Ui_S(8)
    Dim As String bl(0 To 7), bid(0 To 7), bt(0 To 7)
    Dim As Long bk(0 To 7), be(0 To 7), nb = 0
    #macro ADDB(i_, l_, t_, k_, e_)
        bid(nb) = i_: bl(nb) = l_: bt(nb) = t_: bk(nb) = k_: be(nb) = e_: nb += 1
    #endmacro
    Dim As Long awaySec = IIf(og->opponentAway, CLng(Timer - og->awaySince), 0)
    Dim As String opp = Ol_Opp()
    If CBool(active <> 0 AndAlso connected <> 0) AndAlso og->opponentAway AndAlso CBool(awaySec >= og->graceSec) Then
        ADDB("claimwin", Tr("ol.claimwin"), Tr("tip.ol.claimwin"), BTN_PRIMARY, 1)
        ADDB("claimdraw", Tr("ol.claimdraw"), Tr("tip.ol.claimdraw"), BTN_NORMAL, 1)
    ElseIf active AndAlso connected = 0 Then
        ADDB("leave", Tr(IIf(Online_Reconnecting(), "ol.stoptrying", "ol.backtolobby")), Tr("tip.ol.leave"), BTN_PRIMARY, 1)
    ElseIf active Then
        If og->drawOffer = opp Then
            ADDB("accept", Tr("dlg.draw.accept"), Tr("tip.ol.acceptdraw"), BTN_PRIMARY, 1)
            ADDB("decline", Tr("dlg.draw.decline"), Tr("tip.ol.declinedraw"), BTN_NORMAL, 1)
        Else
            ADDB("offer", Tr(IIf(og->drawOffer = og->myColor, "ol.drawoffered", "play.offerdraw")), Tr("tip.offerdraw"), BTN_NORMAL, IIf(og->drawOffer = "" AndAlso og->ply >= 2, 1, 0))
        End If
        If og->ply < 2 Then
            ADDB("abort", Tr("ol.abort"), Tr("tip.ol.abort"), BTN_NORMAL, 1)
        Else
            ADDB("resign", Tr("play.resign"), Tr("tip.resign"), BTN_DANGER, 1)
        End If
        If og->canClaim AndAlso CBool(myTurn <> 0) Then ADDB("claim", Tr("play.claim"), Tr("tip.claim"), BTN_PRIMARY, 1)
    Else
        ADDB("report", Tr("play.report"), Tr("tip.ol.report"), BTN_PRIMARY, IIf(og->ply >= 2, 1, 0))
        ADDB("analyse", Tr("ol.analyse"), Tr("tip.ol.analyse"), BTN_NORMAL, IIf(og->ply >= 1, 1, 0))
        ADDB("copypgn", Tr("play.copypgn"), Tr("tip.copypgn"), BTN_NORMAL, 1)
        ADDB("lobby", Tr("ol.backtolobby"), Tr("tip.ol.lobby"), BTN_NORMAL, 1)
    End If
    ADDB("flip", Tr("play.flip"), Tr("tip.flip"), BTN_NORMAL, 1)
    Dim As Long cols = 2
    Dim As Long rows = (nb + cols - 1) \ cols
    Dim As Long gridH = rows * (bh + bgap)
    Dim As Long bottomCardY = py + ph - Ui_S(12) - gridH - cardH - Ui_S(10)
    Dim As Long listH = bottomCardY - Ui_S(8) - y
    If listH > Ui_S(60) Then Ol_MoveList(ix, y, iw, listH)
    Ol_PlayerCard(ix, bottomCardY, iw, cardH, IIf(topCol = "w", "b", "w"))
    Dim As Long gy = bottomCardY + cardH + Ui_S(10)
    Dim As Long cw = (iw - (cols - 1) * bgap) \ cols
    For i As Long = 0 To nb - 1
        Dim As Long c = i Mod cols, r = i \ cols
        Dim As Long bxx = Ui_MirX(ix + c * (cw + bgap), cw, ix, iw)
        If Ui_Button("og." & bid(i), bxx, gy + r * (bh + bgap), cw, bh, bl(i), bk(i), be(i), bt(i)) Then
            Select Case bid(i)
            Case "claimwin": Online_ClaimAbandonment(True)
            Case "claimdraw": Online_ClaimAbandonment(False)
            Case "leave"
                ' the game goes on on the server; the opponent may claim it
                If Online_Reconnecting() Then Online_Disconnect()
                Online_ClearGame()
                gOl.gameId = ""
                App_Go(SCR_ONLINE)
            Case "accept": Online_AcceptDraw()
            Case "decline": Online_DeclineDraw()
            Case "offer"
                Online_OfferDraw()
                Ol_Msg(Tr("ol.msg.youoffered"))
            Case "abort": Online_Abort()
            Case "resign": gOl.dlg = OD_RESIGN
            Case "claim": Online_ClaimDraw()
            Case "report"
                Dim As String fn = Game_GetTag(gOl.g, "CTArchive")
                Report_Open(gOl.g, IIf(og->myColor = "w", CLR_WHITE, CLR_BLACK), fn)
                App_Go(SCR_REPORT)
            Case "analyse"
                Play_StartNew(PM_ANALYSIS, "")
                Game_CopyFrom(gPlay.g, gOl.g)
                gPlay.bv.flipped = gOl.bv.flipped
                Game_GoTo(gPlay.g, Game_MainlineEnd(gPlay.g))
                Play_SyncLastMove()
                App_Go(SCR_PLAY)
            Case "copypgn"
                Plat_SetClipboard(Pgn_Export(gOl.g))
                Ui_Toast(Tr("play.copiedpgn"), TOAST_GOOD)
            Case "lobby"
                Online_ClearGame()
                gOl.gameId = ""
                If Online_LoggedIn() AndAlso gOl.subscribed = 0 Then Online_LobbySubscribe(): gOl.subscribed = 1
                App_Go(SCR_ONLINE)
            Case "flip": gOl.bv.flipped = 1 - gOl.bv.flipped
            End Select
        End If
    Next
    If gOl.dlg = OD_NONE AndAlso gUi.focus <> "board" Then
        If Ui_KeyPressed(Asc("f")) Then gOl.bv.flipped = 1 - gOl.bv.flipped
        If Ui_KeyPressed(KEY_ESC) Then App_Go(SCR_ONLINE)
    End If
    Ui_Block(0)
    Ol_Dialogs()
End Sub

' ---- profile and match history ----

Sub OnlineProfile_Frame()
    If gOl.dlg <> OD_NONE Then Ui_Block(1)
    Dim As Long top = App_TopBar()
    Dim As Long own = IIf(gOl.profileName = "", 1, 0)
    Dim As OnlineProfile Ptr pr = Online_Profile()
    Dim As Long ready = IIf(Online_Status() = OL_READY, 1, 0)
    Dim As Long m = Ui_S(16)
    Dim As Long availH = gCv.h - top - 2 * m
    Dim As Long lw = gCv.w * 34 \ 100
    If lw > Ui_S(440) Then lw = Ui_S(440)
    Dim As Long px = Ui_MirX(m, lw, 0, gCv.w), py = top + m
    Ui_Panel(px, py, lw, availH)
    Dim As Long ix = px + Ui_S(18), iw = lw - Ui_S(36)
    Dim As Long y = py + Ui_S(14)
    Dim As Long bh = Ui_S(38)
    y += Ol_Heading(ix, y, iw, Tr(IIf(own, "ol.prof.mine", "ol.prof.title")))
    If Not pr->valid Then
        Ui_TextBlock(ix, y, iw, Tr(IIf(ready, "ol.loading", "ol.st.offline")), FS_BODY, gTheme.textDim)
    Else
        Ui_Label(ix, y, iw, Ui_S(40), Bidi_Iso(pr->playerName), FS_TITLE, gTheme.text, ALIGN_START, FACE_BOLD)
        y += Ui_S(46)
        y += Ui_TextBlock(ix, y, iw, TrF(IIf(pr->provisional, "ol.prof.ratingprov", "ol.prof.rating"), Bidi_Iso(Str(pr->rating))), FS_BODY, gTheme.text) + Ui_S(4)
        y += Ui_TextBlock(ix, y, iw, TrF("ol.prof.since", Bidi_Iso(pr->memberSince)), FS_SMALL, gTheme.textDim) + Ui_S(14)
        Dim As String lbl(0 To 4) = {Tr("ol.prof.games"), Tr("ol.prof.won"), Tr("ol.prof.drawn"), Tr("ol.prof.lost"), Tr("ol.prof.score")}
        Dim As String vals(0 To 4)
        vals(0) = Str(pr->games): vals(1) = Str(pr->wins): vals(2) = Str(pr->draws): vals(3) = Str(pr->losses)
        vals(4) = IIf(pr->games > 0, Bidi_Iso(Int((pr->wins + pr->draws * 0.5) * 100 / pr->games + 0.5) & "%"), "-")
        For k As Long = 0 To 4
            Ui_Label(Ui_MirX(ix, iw * 6 \ 10, ix, iw), y, iw * 6 \ 10, Ui_S(30), lbl(k), FS_BODY, gTheme.textDim)
            Ui_Label(Ui_MirX(ix + iw * 6 \ 10, iw * 4 \ 10, ix, iw), y, iw * 4 \ 10, Ui_S(30), vals(k), FS_BODY, gTheme.text, ALIGN_START, FACE_BOLD)
            y += Ui_S(30)
        Next
        y += Ui_S(10)
        Ui_TextBlock(ix, y, iw, Tr("ol.prof.note"), FS_SMALL, gTheme.textDim)
        If own Then
            If Ui_Button("ol.delete", ix, py + availH - bh - Ui_S(14), iw, bh, Tr("ol.delete"), BTN_DANGER, ready, Tr("tip.ol.delete")) Then
                gOl.fPass = "": gOl.fErr = "": gOl.dlg = OD_DELETE
                Ui_SetFocus("ol.f.delpass")
            End If
        End If
    End If
    ' games
    Dim As Long rxL = m + lw + Ui_S(16)
    Dim As Long rw = gCv.w - rxL - m
    Dim As Long rx = Ui_MirX(rxL, rw, 0, gCv.w)
    Ui_Panel(rx, py, rw, availH)
    Dim As Long jx = rx + Ui_S(16), jw = rw - Ui_S(32)
    Dim As Long ry = py + Ui_S(14)
    ry += Ol_Heading(jx, ry, jw, Tr(IIf(own, "ol.prof.history", "ol.prof.recent")))
    Dim As Long n = IIf(own, Online_HistoryCount(), pr->recentCount)
    Dim As Long rowH = Ui_S(40)
    Dim As Long footH = IIf(own, bh + Ui_S(20), 0)
    Dim As Long listH = py + availH - footH - ry - Ui_S(8)
    Dim As Long loff = Ui_ScrollBegin("ol.games", rx + 2, ry, rw - 4, listH, n * rowH + Ui_S(8))
    Dim As Long rpw = Ui_S(110)
    For k As Long = 0 To n - 1
        Dim As OnlineGameSummary Ptr gs = IIf(own, Online_HistoryEntry(k), @pr->recent(k))
        If gs = 0 Then Exit For
        Dim As Long yy = ry + k * rowH - loff
        If (k Mod 2) = 0 Then Cv_FillRect(gCv, jx - Ui_S(6), yy, jw + Ui_S(12), rowH, Col_Alpha(gTheme.text, 10))
        Dim As Long dw = Ui_S(70)
        Ui_Label(Ui_MirX(jx, dw, jx, jw), yy, dw, rowH, Bidi_Iso(Mid(gs->dateText, 6)), FS_SMALL, gTheme.textDim)
        Dim As Long isz = Ui_S(22)
        Piece_Draw(gCv, MakePiece(IIf(gs->colour = "w", CLR_WHITE, CLR_BLACK), PC_KING), Ui_MirX(jx + dw, isz, jx, jw), yy + (rowH - isz) \ 2, isz)
        Dim As Long ow = jw - dw - isz - rpw - Ui_S(230)
        If ow < Ui_S(100) Then ow = Ui_S(100)
        Dim As Long ox = jx + dw + isz + Ui_S(8)
        Ui_Label(Ui_MirX(ox, ow, jx, jw), yy, ow, rowH, TrF("ol.prof.vs", Bidi_Iso(gs->opponent)), FS_BODY, gTheme.text)
        Dim As Long oux = ox + ow + Ui_S(8), ouw = Ui_S(100)
        Dim As ULong oc = gTheme.textDim
        If gs->outcome = "win" Then oc = gTheme.good
        If gs->outcome = "loss" Then oc = gTheme.danger
        Ui_Label(Ui_MirX(oux, ouw, jx, jw), yy, ouw, rowH, Tr("ol.outcome." & IIf(gs->outcome = "", "aborted", gs->outcome)), FS_BODY, oc, ALIGN_START, FACE_BOLD)
        Dim As Long tcx = oux + ouw + Ui_S(8), tcw = jw - (tcx - jx) - rpw - Ui_S(8)
        Ui_Label(Ui_MirX(tcx, tcw, jx, jw), yy, tcw, rowH, Ol_TimeText(gs->minutes, gs->increment) & IIf(gs->rated, " " & Tr("ol.rated"), ""), FS_SMALL, gTheme.textDim)
        If Ui_Button("ol.replay" & k, Ui_MirX(jx + jw - rpw, rpw, jx, jw), yy + Ui_S(4), rpw, rowH - Ui_S(8), Tr("ol.replay"), BTN_NORMAL, IIf(ready AndAlso gs->outcome <> "aborted", 1, 0), Tr("tip.ol.replay")) Then Online_RequestGameRecord(gs->gameId)
    Next
    If n = 0 AndAlso pr->valid Then Ui_TextBlock(jx, ry - loff, jw, Tr("ol.prof.nogames"), FS_BODY, gTheme.textDim)
    Ui_ScrollEnd()
    If own Then
        Dim As Long fy = py + availH - footH + Ui_S(6)
        Dim As Long fw = (jw - Ui_S(10)) \ 2
        If Ui_Button("ol.newer", Ui_MirX(jx, fw, jx, jw), fy, fw, bh, Tr("ol.newer"), BTN_NORMAL, IIf(gOl.histOffset > 0 AndAlso ready, 1, 0)) Then
            gOl.histOffset = IIf(gOl.histOffset >= 20, gOl.histOffset - 20, 0)
            Online_RequestHistory(gOl.histOffset)
        End If
        If Ui_Button("ol.older", Ui_MirX(jx + fw + Ui_S(10), fw, jx, jw), fy, fw, bh, Tr("ol.older"), BTN_NORMAL, IIf(Online_HistoryCount() >= 20 AndAlso ready, 1, 0)) Then
            gOl.histOffset += 20
            Online_RequestHistory(gOl.histOffset)
        End If
    End If
    If Ui_KeyPressed(KEY_ESC) AndAlso gOl.dlg = OD_NONE Then App_Go(SCR_ONLINE)
    Ui_Block(0)
    Ol_Dialogs()
End Sub

' ---- leaderboard ----

Sub OnlineLeaders_Frame()
    If gOl.dlg <> OD_NONE Then Ui_Block(1)
    Dim As Long top = App_TopBar()
    Dim As Long m = Ui_S(16)
    Dim As Long availH = gCv.h - top - 2 * m
    Dim As Long pw = gCv.w - 2 * m
    If pw > Ui_S(900) Then pw = Ui_S(900)
    Dim As Long px = (gCv.w - pw) \ 2, py = top + m
    Ui_Panel(px, py, pw, availH)
    Dim As Long ix = px + Ui_S(18), iw = pw - Ui_S(36)
    Dim As Long y = py + Ui_S(14)
    Dim As Long bh = Ui_S(38)
    y += Ol_Heading(ix, y, iw, Tr("ol.leaderboard"))
    Dim As Long c1 = Ui_S(80), c3 = Ui_S(130), c4 = Ui_S(150)
    Dim As Long c2 = iw - c1 - c3 - c4
    Dim As Long hx(0 To 3) = {ix, ix + c1, ix + c1 + c2, ix + c1 + c2 + c3}
    Dim As Long hw(0 To 3) = {c1, c2, c3, c4}
    Dim As String hl(0 To 3) = {Tr("ol.lb.rank"), Tr("ol.lb.player"), Tr("ol.lb.rating"), Tr("ol.lb.games")}
    For k As Long = 0 To 3
        Ui_Label(Ui_MirX(hx(k), hw(k), ix, iw), y, hw(k), Ui_S(30), hl(k), FS_BODY, gTheme.textDim, ALIGN_START, FACE_BOLD)
    Next
    y += Ui_S(34)
    Dim As Long rowH = Ui_S(36)
    Dim As Long noteH = Ui_TextHeight(Tr("ol.lb.note"), FS_SMALL, iw)
    Dim As Long listH = py + availH - y - bh - noteH - Ui_S(40)
    Dim As Long n = Online_LeaderCount()
    Dim As Long loff = Ui_ScrollBegin("ol.lb", px + 2, y, pw - 4, listH, n * rowH + Ui_S(8))
    For k As Long = 0 To n - 1
        Dim As OnlineLeaderEntry Ptr e = Online_LeaderEntry(k)
        Dim As Long yy = y + k * rowH - loff
        If (k Mod 2) = 0 Then Cv_FillRect(gCv, ix - Ui_S(6), yy, iw + Ui_S(12), rowH, Col_Alpha(gTheme.text, 10))
        Dim As Long isMe = IIf(e->playerName = Online_MyName(), 1, 0)
        Dim As ULong c = IIf(isMe, gTheme.good, gTheme.text)
        Ui_Label(Ui_MirX(hx(0), hw(0), ix, iw), yy, hw(0), rowH, Str(e->rank), FS_BODY, c)
        If Ol_NameLink("ol.lbp" & k, Ui_MirX(hx(1), hw(1) - Ui_S(10), ix, iw), yy, hw(1) - Ui_S(10), rowH, e->playerName, TrF("tip.ol.showprofile", Bidi_Iso(e->playerName))) Then Online_ShowProfile(e->playerName)
        Ui_Label(Ui_MirX(hx(2), hw(2), ix, iw), yy, hw(2), rowH, Bidi_Iso(e->rating & IIf(e->provisional, "?", "")), FS_BODY, c, ALIGN_START, FACE_BOLD)
        Ui_Label(Ui_MirX(hx(3), hw(3), ix, iw), yy, hw(3), rowH, Str(e->games), FS_BODY, gTheme.textDim)
    Next
    If n = 0 Then Ui_TextBlock(ix, y - loff, iw, Tr(IIf(Online_Status() = OL_READY, "ol.lb.empty", "ol.st.offline")), FS_BODY, gTheme.textDim)
    Ui_ScrollEnd()
    Dim As Long ny = py + availH - bh - noteH - Ui_S(26)
    Ui_TextBlock(ix, ny, iw, Tr("ol.lb.note"), FS_SMALL, gTheme.textDim)
    Dim As Long fy = py + availH - bh - Ui_S(14)
    Dim As Long fw = (iw - Ui_S(20)) \ 3
    Dim As Long offs = Online_LeaderOffset()
    If Ui_Button("ol.lbup", Ui_MirX(ix, fw, ix, iw), fy, fw, bh, Tr("ol.lb.higher"), BTN_NORMAL, IIf(offs > 0, 1, 0)) Then Online_RequestLeaderboard(IIf(offs >= 20, offs - 20, 0))
    If Ui_Button("ol.lbdown", Ui_MirX(ix + fw + Ui_S(10), fw, ix, iw), fy, fw, bh, Tr("ol.lb.lower"), BTN_NORMAL, IIf(offs + n < Online_LeaderTotal(), 1, 0)) Then Online_RequestLeaderboard(offs + 20)
    If Ui_Button("ol.lbback", Ui_MirX(ix + 2 * (fw + Ui_S(10)), fw, ix, iw), fy, fw, bh, Tr("ol.backtolobby"), BTN_PRIMARY) Then App_Go(SCR_ONLINE)
    If Ui_KeyPressed(KEY_ESC) AndAlso gOl.dlg = OD_NONE Then App_Go(SCR_ONLINE)
    Ui_Block(0)
    Ol_Dialogs()
End Sub

' ---- screenshots: the online screens with canned server data (no network) ----

Sub Online_ShotLobby()
    Online_DebugInject(J_("{'type':'welcome','features':{'guests':true,'registration':true,'rated_games':true}}"))
    Online_DebugInject(J_("{'type':'logged_in','player':{'name':'Maya_7','kind':'account','rating':1234,'provisional':true}}"))
    Online_DebugInject(J_("{'type':'lobby','total':6,'players':[{'name':'Maya_7','kind':'account','rating':1234,'status':'available'},{'name':'KnightRider','kind':'account','rating':1388,'status':'available'},{'name':'Guest_Leo','kind':'guest','status':'waiting'},{'name':'PawnStar','kind':'account','rating':1502,'status':'playing'},{'name':'Guest_Sophia','kind':'guest','status':'playing'},{'name':'Guest_Noa','kind':'guest','status':'available'}]}"))
    gOl.msg = ""
    gOl.dlg = OD_NONE
End Sub

Sub Online_ShotGame(ByVal over As Long)
    Online_ClearGame()
    gOl.gameId = ""
    Online_DebugInject(J_("{'type':'game_started','game':{'game_id':'shot','seq':6,'your_color':'w','white':{'name':'Maya_7','kind':'account','rating':1234},'black':{'name':'KnightRider','kind':'account','rating':1388},'rated':true,'time_control':{'initial_seconds':600,'increment_seconds':5},'initial_fen':'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1','moves':['e2e4','e7e5','g1f3','b8c6','f1c4','f8c5','c2c3','g8f6'],'san':['e4','e5','Nf3','Nc6','Bc4','Bc5','c3','Nf6'],'fen':'r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/2P2N2/PP1P1PPP/RNBQK2R w KQkq - 1 5','ply':8,'turn':'w','in_check':false,'status':'active','draw_offer':'b','can_claim_draw':false,'clock':{'white_ms':512300,'black_ms':561800,'running':'w','first_move_ms':null}}}"))
    Ol_Sync()
    If over Then
        Online_DebugInject(J_("{'type':'game_over','game_id':'shot','seq':9,'status':'finished','result':'1-0','termination':'resignation','clock':{'white_ms':512300,'black_ms':561800,'running':null},'pgn':''}"))
        Online_DebugInject(J_("{'type':'rating_update','game_id':'shot','white':{'before':1234,'after':1262,'provisional':true},'black':{'before':1388,'after':1360,'provisional':false}}"))
        gOl.endHandled = 1
    End If
    gOl.msg = ""
    gOl.dlg = OD_NONE
End Sub

Sub Online_ShotProfile()
    gUi.toastMsg = ""
    Dim As String games
    Dim As String opps(0 To 4) = {"KnightRider", "Guest_Sam", "PawnStar", "Guest_Ann", "Rook_Lover"}
    Dim As String outs(0 To 4) = {"win", "loss", "draw", "win", "aborted"}
    For k As Long = 0 To 4
        games &= IIf(k > 0, ",", "") & "{'game_id':'g" & k & "','opponent':'" & opps(k) & "','color':'" & IIf(k Mod 2 = 0, "w", "b") & "','outcome':'" & outs(k) & "','rated':" & IIf(k = 0 OrElse k = 2, "true", "false") & ",'time_control':{'initial_seconds':600,'increment_seconds':" & IIf(k = 1, 5, 0) & "},'date':'2026-12-0" & (7 - k) & "'}"
    Next
    Online_DebugInject(J_("{'type':'profile','profile':{'name':'Maya_7','rating':1262,'provisional':true,'rated_games':5,'games':12,'wins':6,'losses':4,'draws':2,'member_since':'2026-10','recent_games':[" & games & "]}}"))
    Online_DebugInject(J_("{'type':'history','offset':0,'games':[" & games & "]}"))
    gOl.profileName = ""
    gOl.histOffset = 0
End Sub

Sub Online_ShotLeaders()
    gUi.toastMsg = ""
    Dim As String pl
    Dim As String nms(0 To 7) = {"PawnStar", "Rook_Lover", "KnightRider", "Maya_7", "BishopB", "Queenie", "Castle99", "EndgameEli"}
    For k As Long = 0 To 7
        pl &= IIf(k > 0, ",", "") & "{'rank':" & (k + 1) & ",'name':'" & nms(k) & "','rating':" & (1502 - k * 37) & ",'games':" & (40 - k * 4) & ",'provisional':" & IIf(k >= 6, "true", "false") & "}"
    Next
    Online_DebugInject(J_("{'type':'leaderboard','total':8,'offset':0,'players':[" & pl & "]}"))
End Sub

Sub Online_ShotDialog(ByVal which As Long)
    gOl.dlg = which
    gOl.fErr = ""
    Select Case which
    Case OD_GUEST: gOl.fNick = "Maya"
    Case OD_LOGIN: gOl.fUser = "Maya_7": gOl.fPass = "secret-pw": gOl.fRemember = 1
    Case OD_REGISTER: gOl.fUser = "Maya_7": gOl.fPass = "": gOl.fPass2 = "": gOl.fErr = Tr("ol.err.nametaken"): gOl.fRemember = 1
    Case OD_CHALLENGE
        Online_DebugInject(J_("{'type':'challenge_received','challenge':{'challenge_id':'shotch','from':{'name':'KnightRider','kind':'account','rating':1388},'to':{'name':'Maya_7'},'time_control':{'initial_seconds':300,'increment_seconds':2},'rated':true}}"))
        gOl.chId = "shotch"
    End Select
End Sub

Sub Online_ShotReset()
    Online_ClearGame()
    gOl.gameId = ""
    gOl.dlg = OD_NONE
    Online_DebugInject(J_("{'type':'logged_out'}"))
    Online_Disconnect()
End Sub
