' test_online.bas - online play client: JSON writer/accessors, server address checks, protocol state
' from canned server messages, and (optional) a live test against a real server.
'
'   ./tests/test_online                       offline part only
'   CT_ONLINE_URL=ws://127.0.0.1:18765/chess/ws ./tests/test_online
'       also starts a second copy of itself ("--peer"): the two log in as guests, are paired by quick
'       match, play a game to checkmate, test a draw offer, a challenge and an abort; then the first
'       copy registers a throw-away account, resumes its session, logs out and deletes the account.
'       Use a local server (Beginner Chess server, see docs/ONLINE.md) for this full run.
'   CT_ONLINE_GUESTONLY=1 CT_ONLINE_URL=wss://... ./tests/test_online
'       short check that is safe on a public server: two guests, games only by challenging each
'       other (never quick match, so no stranger is paired with the test), no account is created.
#include once "../src/online.bi"
#include once "testutil.bi"

Const Q = Chr(34)
Function J(ByRef s As String) As String       ' 'a' -> "a" for readable canned messages
    Dim As String r = s
    For k As Long = 0 To Len(r) - 1
        If r[k] = 39 Then r[k] = 34
    Next
    Return r
End Function

' ---------------------------------------------------------------- offline part
Sub OfflineTests()
    ' JSON writer and accessors
    Dim As JsonWriter w
    JW_Begin(w)
    JW_Str(w, "type", "move")
    JW_Int(w, "ply", 12)
    JW_BeginObj(w, "tc")
    JW_Int(w, "a", 600)
    JW_Bool(w, "b", True)
    JW_End(w)
    JW_Str(w, "s", "q""x" & Chr(10))
    CheckEq(JW_Text(w), "{""type"":""move"",""ply"":12,""tc"":{""a"":600,""b"":true},""s"":""q\""x\n""}", "writer output")
    Dim As JsonDoc d
    Check(Json_Parse(J("{'a':5,'b':'x','c':null,'d':true,'e':[1,2,3],'f':1791496991000,'g':2.7}"), d), "parse sample")
    Check(Json_GetInt(d, 0, "a") = 5 AndAlso Json_GetInt(d, 0, "zz", 7) = 7, "GetInt and default")
    Check(Json_GetInt(d, 0, "f") = 1791496991000LL, "GetInt 64-bit")
    Check(Json_GetInt(d, 0, "g") = 2, "GetInt of a fraction")
    CheckEq(Json_GetStr(d, 0, "b"), "x", "GetStr")
    CheckEq(Json_GetStr(d, 0, "a", "def"), "def", "GetStr of a number gives the default")
    Check(Json_IsNull(d, 0, "c") AndAlso Json_IsNull(d, 0, "nothere") AndAlso Not Json_IsNull(d, 0, "a"), "IsNull")
    Check(Json_Has(d, 0, "a") AndAlso Not Json_Has(d, 0, "c"), "Has")
    Check(Json_GetBool(d, 0, "d") AndAlso Not Json_GetBool(d, 0, "a"), "GetBool")
    Check(Json_Count(d, Json_Get(d, 0, "e")) = 3 AndAlso Json_Count(d, -1) = 0, "Count")
    Check(Json_Kind(d, 0) = JT_OBJ AndAlso Json_Kind(d, 999) = -1, "Kind")

    ' server addresses
    Dim As Boolean sec
    Dim As String host, path, ek
    Dim As Long port
    Check(Net_ParseUrl("wss://freedomnet.tech/chess/ws", sec, host, port, path, ek) AndAlso sec AndAlso host = "freedomnet.tech" AndAlso port = 443 AndAlso path = "/chess/ws", "default server address")
    Check(Net_ParseUrl("ws://127.0.0.1:18765/chess/ws", sec, host, port, path, ek) AndAlso Not sec AndAlso port = 18765, "local test address")
    Check(Not Net_ParseUrl("ws://example.com/chess/ws", sec, host, port, path, ek) AndAlso ek = "net.err.insecure", "ws:// only for localhost")
    Check(Not Net_ParseUrl("https://example.com/", sec, host, port, path, ek) AndAlso ek = "net.err.url", "wrong scheme")
    Check(Not Net_ParseUrl("wss://user@example.com/", sec, host, port, path, ek), "user name in address")
    Check(Not Net_ParseUrl("wss://exa mple.com/", sec, host, port, path, ek), "space in host")
    Check(Not Net_ParseUrl("wss://example.com:99999/", sec, host, port, path, ek), "bad port")
    Check(Net_ParseUrl("wss://[::1]:8443/x", sec, host, port, path, ek) AndAlso host = "::1" AndAlso port = 8443, "IPv6 address")

    ' names
    Check(Online_ValidNickname("Max_123") AndAlso Not Online_ValidNickname("ab") AndAlso Not Online_ValidNickname("a b c") AndAlso Not Online_ValidNickname("שלום123"), "nicknames")
    Check(Online_ValidUsername("Maya_7") AndAlso Not Online_ValidUsername("GuestMaya"), "user names")

    ' protocol state from canned messages
    Online_DebugInject(J("{'type':'welcome','features':{'guests':true,'registration':true,'rated_games':false}}"))
    Check(CBool(Online_Status() = OL_READY) AndAlso Online_Feature("guests") AndAlso Online_Feature("registration") AndAlso Not Online_Feature("rated_games"), "welcome features")
    Online_DebugInject(J("{'type':'logged_in','player':{'name':'Maya_7','kind':'account','rating':1234,'provisional':true},'session_token':'tok123'}"))
    Check(Online_LoggedIn() AndAlso CBool(Online_MyName() = "Maya_7" AndAlso Online_MyKind() = "account" AndAlso Online_MyRating() = 1234) AndAlso Online_MyProvisional(), "logged in")
    CheckEq(Online_SessionToken(), "tok123", "session token kept")
    Online_DebugInject(J("{'type':'lobby','total':3,'players':[{'name':'Maya_7','kind':'account','rating':1234,'status':'available'},{'name':'Guest_Leo','kind':'guest','status':'waiting'},{'name':'Ann','kind':'account','rating':1500,'status':'playing'}]}"))
    Check(Online_LobbyCount() = 3 AndAlso Online_LobbyTotal() = 3, "lobby size")
    Check(Online_LobbyEntry(1)->playerName = "Guest_Leo" AndAlso Online_LobbyEntry(1)->rating = -1 AndAlso Online_LobbyEntry(2)->rating = 1500 AndAlso Online_LobbyEntry(1)->status = "waiting", "lobby entries")
    Check(Online_LobbyEntry(3) = 0, "lobby out of range")
    Online_DebugInject(J("{'type':'challenge_received','challenge':{'challenge_id':'ch1','from':{'name':'Ann','kind':'account','rating':1500},'to':{'name':'Maya_7'},'time_control':{'initial_seconds':300,'increment_seconds':2},'rated':true}}"))
    Check(CBool(Online_IncomingCount() = 1 AndAlso Online_Incoming(0)->playerName = "Ann" AndAlso Online_Incoming(0)->minutes = 5 AndAlso Online_Incoming(0)->increment = 2) AndAlso Online_Incoming(0)->rated, "challenge received")
    Online_DebugInject(J("{'type':'challenge_expired','challenge_id':'ch1'}"))
    Check(Online_IncomingCount() = 0, "challenge expired")
    Online_DebugInject(J("{'type':'challenge_sent','challenge':{'challenge_id':'ch2','from':{'name':'Maya_7'},'to':{'name':'Guest_Leo','kind':'guest'},'time_control':{'initial_seconds':600,'increment_seconds':0},'rated':false}}"))
    Check(Online_Outgoing()->challengeId = "ch2" AndAlso Online_Outgoing()->playerName = "Guest_Leo", "challenge sent")
    Online_DebugInject(J("{'type':'challenge_declined','challenge_id':'ch2'}"))
    Check(Online_Outgoing()->challengeId = "", "challenge declined")

    Online_DebugInject(J("{'type':'game_started','game':{'game_id':'g1','seq':1,'your_color':'b','white':{'name':'Ann','kind':'account','rating':1500},'black':{'name':'Maya_7','kind':'account','rating':1234},'rated':true,'time_control':{'initial_seconds':300,'increment_seconds':2},'initial_fen':'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1','moves':['e2e4'],'san':['e4'],'fen':'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1','ply':1,'turn':'b','in_check':false,'status':'active','result':null,'termination':null,'draw_offer':null,'can_claim_draw':false,'clock':{'white_ms':300000,'black_ms':300000,'running':'b','first_move_ms':30000}}}"))
    Dim As OnlineGame Ptr g = Online_Game()
    Check(g->active AndAlso g->gameId = "g1" AndAlso g->myColor = "b" AndAlso g->ply = 1 AndAlso g->moves(0) = "e2e4" AndAlso g->sans(0) = "e4", "game snapshot")
    Check(CBool(g->whiteRating = 1500 AndAlso g->blackRating = 1234) AndAlso g->rated AndAlso g->initialSec = 300 AndAlso g->incrementSec = 2, "game players and time")
    Check(g->running = "b" AndAlso g->firstMoveMs = 30000 AndAlso g->blackMs = 300000, "clock")
    Check(Online_ClockMs("b", g->clockAt + 1.5) = 298500 AndAlso Online_ClockMs("w", g->clockAt + 1.5) = 300000, "clock counts down locally")
    Online_DebugInject(J("{'type':'move_accepted','game_id':'g1','seq':2,'ply':2,'move':'e7e5','san':'e5','fen':'x','turn':'w','in_check':false,'draw_offer':null,'can_claim_draw':false,'clock':{'white_ms':299000,'black_ms':297000,'running':'w','first_move_ms':null}}"))
    Check(CBool(g->ply = 2 AndAlso g->moves(1) = "e7e5" AndAlso g->turn = "w" AndAlso g->firstMoveMs = -1) AndAlso Not g->needResync, "next move appended")
    Online_DebugInject(J("{'type':'move_accepted','game_id':'g1','seq':2,'ply':2,'move':'e7e5','san':'e5','fen':'x','turn':'w'}"))
    Check(g->ply = 2 AndAlso Not g->needResync, "repeated answer ignored")
    ' a gap: the client asks for the whole state (not sent here: no connection, but the flag is set)
    Online_DebugInject(J("{'type':'move_accepted','game_id':'g1','seq':5,'ply':4,'move':'b8c6','san':'Nc6','fen':'x','turn':'w'}"))
    Check(g->ply = 2 AndAlso g->needResync, "gap detected")
    Online_DebugInject(J("{'type':'draw_offered','game_id':'g1','by':'white','seq':6}"))
    CheckEq(g->drawOffer, "w", "draw offered by the opponent")
    Online_DebugInject(J("{'type':'opponent_disconnected','game_id':'g1','grace_seconds':45}"))
    Check(g->opponentAway AndAlso g->graceSec = 45, "opponent away")
    Online_DebugInject(J("{'type':'opponent_reconnected','game_id':'g1'}"))
    Check(Not g->opponentAway, "opponent back")
    Online_DebugInject(J("{'type':'game_over','game_id':'g1','seq':9,'status':'finished','result':'0-1','termination':'resignation','pgn':'[Event \""x\""]'}"))
    Check(g->status = "finished" AndAlso g->result = "0-1" AndAlso g->termination = "resignation" AndAlso g->drawOffer = "", "game over")
    Online_DebugInject(J("{'type':'rating_update','game_id':'g1','white':{'before':1500,'after':1480,'provisional':false},'black':{'before':1234,'after':1262,'provisional':true}}"))
    Check(g->myBefore = 1234 AndAlso g->myAfter = 1262 AndAlso Online_MyRating() = 1262, "rating update for my colour")
    Online_DebugInject(J("{'type':'leaderboard','total':57,'offset':20,'players':[{'rank':21,'name':'Ann','rating':1480,'games':31,'provisional':false}]}"))
    Check(Online_LeaderCount() = 1 AndAlso Online_LeaderTotal() = 57 AndAlso Online_LeaderOffset() = 20 AndAlso Online_LeaderEntry(0)->rank = 21, "leaderboard")
    Online_DebugInject(J("{'type':'profile','profile':{'name':'Ann','rating':1480,'provisional':false,'rated_games':31,'games':40,'wins':20,'losses':15,'draws':5,'member_since':'2026-10','recent_games':[{'game_id':'g1','white':'Ann','black':'Maya_7','opponent':'Maya_7','color':'w','outcome':'loss','result':'0-1','termination':'resignation','rated':true,'time_control':{'initial_seconds':300,'increment_seconds':2},'date':'2026-12-07'}]}}"))
    Dim As OnlineProfile Ptr pr = Online_Profile()
    Check(pr->valid AndAlso pr->playerName = "Ann" AndAlso pr->games = 40 AndAlso pr->recentCount = 1 AndAlso pr->recent(0).outcome = "loss" AndAlso pr->recent(0).minutes = 5, "profile")
    ' errors become events with code and request type; unreadable messages too
    Dim As OnlineEvent ev
    While Online_NextEvent(ev): Wend
    Online_DebugInject(J("{'type':'error','code':'rate_limited','message':'Too many.'}"))
    Check(Online_NextEvent(ev) AndAlso ev.kind = "error" AndAlso ev.code = "rate_limited" AndAlso ev.message = "Too many.", "error event")
    Online_DebugInject("not json")
    Check(Online_NextEvent(ev) AndAlso ev.kind = "protocol_error", "unreadable message")
    Online_DebugInject(J("{'type':'logged_out'}"))
    Check(Not Online_LoggedIn() AndAlso Online_SessionToken() = "" AndAlso Online_LobbyCount() = 0, "logged out forgets the login")
    Online_ClearGame()
    Check(Not Online_Game()->active, "game cleared")
    ' no requests can be sent without a connection
    Online_Disconnect()
    Check(Online_LoginGuest("Test") = "" AndAlso Online_PendingCount() = 0, "no requests while offline")
End Sub

' ---------------------------------------------------------------- live part
Dim Shared As String gLog, gRole

Sub Note(ByRef s As String)
    Print "[" & gRole & "] " & s
End Sub

' Pumps the client until an event of one of the kinds ("|a|b|") arrives, or the time runs out.
Function WaitEvent(ByRef kinds As String, ByVal seconds As Double, ByRef ev As OnlineEvent) As Boolean
    Dim As Double t0 = Timer
    While Timer - t0 < seconds
        Online_Update(Timer)
        While Online_NextEvent(ev)
            If ev.kind = "error" Then Note("error " & ev.requestType & "/" & ev.code & ": " & ev.message)
            If InStr(kinds, "|" & ev.kind & "|") > 0 Then Return True
            If ev.kind = "connection_lost" OrElse ev.kind = "connection_closed" Then Note("connection ended: " & ev.key & " " & ev.message): Return False
        Wend
        Sleep 15, 1
    Wend
    Note("timeout waiting for " & kinds)
    Return False
End Function

Function WaitReady(ByVal seconds As Double) As Boolean
    Dim As Double t0 = Timer
    While Timer - t0 < seconds
        Online_Update(Timer)
        If Online_Status() = OL_READY Then Return True
        If Online_Status() = OL_LOST Then Note("lost: " & Online_StatusKey() & " " & Online_StatusDetail()): Return False
        Sleep 15, 1
    Wend
    Return False
End Function

' Plays the scripted moves for my colour until the game ends or `untilPly` moves are on the board.
Function PlayScript(ByRef moves As String, ByVal untilPly As Long = 999) As Boolean
    Dim As OnlineGame Ptr g = Online_Game()
    Dim As String mv(0 To 15)
    Dim As Long n = 0, a = 1
    Dim As String ms = moves & " "
    While a <= Len(ms)
        Dim As Long b = InStr(a, ms, " ")
        If b > a Then mv(n) = Mid(ms, a, b - a): n += 1
        a = b + 1
    Wend
    Dim As Double t0 = Timer
    Dim As Long sentPly = -1
    Dim As OnlineEvent ev
    While Timer - t0 < 30
        Online_Update(Timer)
        While Online_NextEvent(ev)
            If ev.kind = "error" Then Note("error " & ev.requestType & "/" & ev.code & ": " & ev.message)
        Wend
        If g->status <> "active" OrElse g->ply >= untilPly Then Return True
        If g->turn = g->myColor AndAlso g->ply < n AndAlso sentPly <> g->ply Then
            sentPly = g->ply
            Online_SendMove(mv(g->ply))
        End If
        Sleep 15, 1
    Wend
    Return False
End Function

' A challenges B by name (only test players are ever challenged), B accepts; waits for the game.
Function StartByChallenge(ByVal isPeer As Boolean, ByVal minutes As Long, ByVal inc As Long) As Boolean
    Dim As OnlineEvent ev
    If Not isPeer Then
        Dim As String other
        Dim As Double t0 = Timer
        While other = "" AndAlso Timer - t0 < 10
            Online_LobbySubscribe()
            WaitEvent("|lobby|", 3, ev)
            For k As Long = 0 To Online_LobbyCount() - 1
                Dim As String nm = Online_LobbyEntry(k)->playerName
                If Left(nm, 12) = "Guest_CtTest" AndAlso nm <> Online_MyName() AndAlso Online_LobbyEntry(k)->status = "available" Then other = nm
            Next
        Wend
        Check(other <> "", "A: peer found in the lobby")
        If other = "" Then Return False
        Online_Challenge(other, minutes, inc, False)
        ' (only the event: the peer may accept so fast that game_started has already cleared the outgoing challenge)
        Check(WaitEvent("|challenge_sent|", 10, ev), "A: challenge sent")
    Else
        Check(WaitEvent("|challenge_received|", 20, ev) AndAlso Online_IncomingCount() = 1, "B: challenge received")
        If Online_IncomingCount() <> 1 Then Return False
        Check(Online_Incoming(0)->minutes = minutes AndAlso Online_Incoming(0)->increment = inc, "B: challenge time control")
        Online_ChallengeAccept(Online_Incoming(0)->challengeId)
    End If
    Return WaitEvent("|game_started|", 15, ev)
End Function

Function LiveTests(ByRef url As String, ByVal isPeer As Boolean) As Long
    Dim As Boolean guestOnly = (Environ("CT_ONLINE_GUESTONLY") = "1")
    gRole = IIf(isPeer, "B", "A")
    Dim As String ek
    Dim As String sfx = Hex(CLngInt(Timer * 1000) And &hFFFFF)
    Dim As String nick = "CtTest" & gRole & sfx
    Online_SetClient("ChessTeacher", "test")
    Check(Online_Connect(url, ek), gRole & ": connect started " & ek)
    Check(WaitReady(10), gRole & ": greeted")
    Check(Online_Feature("guests"), gRole & ": guests allowed")
    Online_LoginGuest(nick)
    Dim As OnlineEvent ev
    Check(WaitEvent("|logged_in|", 10, ev) AndAlso Online_MyName() = "Guest_" & nick AndAlso Online_MyKind() = "guest", gRole & ": guest login")
    Check(Online_SessionToken() <> "", gRole & ": guest session token (for reconnecting)")
    Online_LobbySubscribe()
    Check(WaitEvent("|lobby|", 10, ev) AndAlso Online_LobbyTotal() >= 1, gRole & ": lobby")
    ' 1. quick match (3 minutes, no increment), fool's mate
    If guestOnly Then
        Check(StartByChallenge(isPeer, 3, 0), gRole & ": first game started by challenge")
    Else
        Online_QuickMatch(3, 0, False)
        Check(WaitEvent("|game_started|", 20, ev), gRole & ": paired by quick match")
    End If
    Dim As OnlineGame Ptr g = Online_Game()
    Note("game " & g->gameId & ", I am " & g->myColor & " (" & g->whiteName & " - " & g->blackName & ")")
    ' several messages may be handled in one update (seen with WinHTTP): the opponent's first move may be in already
    Check(g->initialSec = 180 AndAlso g->ply <= 1 AndAlso g->status = "active" AndAlso g->firstMoveMs > 0, gRole & ": new game snapshot")
    Check(PlayScript("f2f3 e7e5 g2g4 d8h4"), gRole & ": game played to the end")
    Check(g->status = "finished" AndAlso g->result = "0-1" AndAlso g->termination = "checkmate" AndAlso g->ply = 4, gRole & ": checkmate result " & g->result & " " & g->termination)
    Check(g->sans(3) = "Qh4#", gRole & ": server SAN " & g->sans(3))
    If g->pgn = "" Then WaitEvent("|game_over|", 2, ev)
    Check(InStr(g->pgn, "Qh4#") > 0, gRole & ": PGN of the game")
    ' 2. challenge by name: A challenges B, B accepts, A aborts before the first move
    Online_ClearGame()
    Check(StartByChallenge(isPeer, 5, 2) AndAlso g->incrementSec = 2, gRole & ": challenge game started")
    ' abort before anyone moved: only the challenger does it
    If Not isPeer Then
        Online_Abort()
    End If
    Dim As Double ta = Timer
    While g->status = "active" AndAlso Timer - ta < 10
        WaitEvent("|game_over|", 1, ev)
    Wend
    Check(g->status = "aborted" AndAlso g->termination = "aborted_by_player", gRole & ": aborted game " & g->status & " " & g->termination)
    ' 3. another game: White offers a draw, Black declines; Black offers, White accepts
    Online_ClearGame()
    If guestOnly Then
        Check(StartByChallenge(isPeer, 10, 5), gRole & ": third game started by challenge")
    Else
        Online_QuickMatch(10, 5, False)
        Check(WaitEvent("|game_started|", 20, ev), gRole & ": second quick match")
    End If
    Check(PlayScript("e2e4 e7e5", 2) AndAlso g->ply = 2, gRole & ": opening moves")
    If g->myColor = "w" Then
        Online_OfferDraw()
        ' events stay queued, but the game state may already include the counter-offer
        Check(WaitEvent("|draw_declined|", 10, ev), "W: draw declined")
        Check(WaitEvent("|draw_offered|", 10, ev) AndAlso g->drawOffer = "b", "W: counter-offer arrives")
        Online_AcceptDraw()
    Else
        ' PlayScript may already have consumed the event together with the last move
        If g->drawOffer <> "w" Then WaitEvent("|draw_offered|", 10, ev)
        Check(g->drawOffer = "w", "B: draw offer arrives")
        Online_DeclineDraw()
        Check(WaitEvent("|ok|", 10, ev) AndAlso ev.requestType = "decline_draw", "B: decline confirmed")
        Online_OfferDraw()
    End If
    Dim As Double td = Timer
    While g->status = "active" AndAlso Timer - td < 10
        WaitEvent("|game_over|", 1, ev)
    Wend
    Check(g->status = "finished" AndAlso g->result = "1/2-1/2" AndAlso g->termination = "agreement", gRole & ": draw by agreement " & g->result & " " & g->termination)
    ' 4. accounts (A only): register, resume with the token on a new connection, logout, delete
    '    (the server allows 5 delete_account requests per IP and hour: each run uses 2, so restart
    '    the local server after two runs or these checks fail with rate_limited)
    If Not isPeer AndAlso Not guestOnly Then
        Online_Disconnect()
        Check(Online_Connect(url, ek) AndAlso WaitReady(10), "A: reconnect for accounts")
        Dim As String user = "Ct" & sfx, pass = "pw-" & sfx & "-secret"
        Online_Register(user, pass)
        Check(WaitEvent("|logged_in|", 10, ev) AndAlso Online_MyKind() = "account" AndAlso Online_MyRating() = 1200, "A: account registered")
        Dim As String tok = Online_SessionToken()
        Check(tok <> "", "A: session token")
        Online_Disconnect()
        Check(Online_Connect(url, ek) AndAlso WaitReady(10), "A: new connection")
        Online_Resume(tok)
        Check(WaitEvent("|logged_in|", 10, ev) AndAlso Online_MyName() = user, "A: resumed with the token")
        Online_RequestProfile("")
        Check(WaitEvent("|profile|", 10, ev) AndAlso Online_Profile()->playerName = user AndAlso Online_Profile()->games = 0, "A: own profile")
        Online_RequestHistory(0)
        Check(WaitEvent("|history|", 10, ev) AndAlso Online_HistoryCount() = 0, "A: empty history")
        Online_RequestLeaderboard(0)
        Check(WaitEvent("|leaderboard|", 10, ev), "A: leaderboard")
        Online_Login(user, "wrong-password")
        Check(WaitEvent("|error|", 10, ev) AndAlso ev.requestType = "login", "A: second login on a logged-in connection refused")
        Online_DeleteAccount("wrong-password")
        Check(WaitEvent("|error|", 10, ev) AndAlso ev.code = "forbidden", "A: delete needs the right password")
        Online_DeleteAccount(pass)
        Check(WaitEvent("|account_deleted|", 10, ev) AndAlso Not Online_LoggedIn(), "A: account deleted")
        Online_Resume(tok)
        Check(WaitEvent("|error|", 10, ev) AndAlso ev.code = "not_authenticated", "A: old token no longer works")
    End If
    Online_Disconnect()
    Check(Online_Status() = OL_OFFLINE, gRole & ": disconnected")
    Return 0
End Function

' ---------------------------------------------------------------- main
Dim As String url = Environ("CT_ONLINE_URL")
If Command(1) = "--peer" Then
    LiveTests(url, True)
    Net_Shutdown()
    End Test_Finish("test_online (peer)")
End If
OfflineTests()
If url <> "" Then
    Dim As String self = Command(0)
    ' the peer runs in the background; its own result is printed by it
    #ifdef __FB_WIN32__
        Shell "start /b " & self & " --peer"
    #else
        Shell self & " --peer &"
    #endif
    Sleep 300, 1
    LiveTests(url, False)
    Sleep 1500, 1          ' let the peer finish its last steps and print
Else
    Print "test_online: live part skipped (set CT_ONLINE_URL to a local test server)"
End If
Net_Shutdown()
End Test_Finish("test_online")
