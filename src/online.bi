' online.bi - client side of the Beginner Chess multiplayer protocol, version 1 (GUI-free).
' Protocol: ../ChessMaster/docs/PROTOCOL.md (the user's Beginner Chess server; Chess Teacher shares
' its lobby, accounts and ratings). Ported from Beginner Chess (the user's own program).
'
' Runs entirely in the main thread: Online_Update (once per frame) takes the messages net.bas has
' received, updates the state below and produces events for the screens (Online_NextEvent).
' Requests are sent with the functions below; answers come back as events with the same request id.
' The server is authoritative: the local copy of a game is only changed by server messages.
' All texts for people are translation keys; the English text of server errors only goes to the log.
#pragma once
#include once "json.bi"
#include once "net.bi"

Const ONLINE_PROTOCOL_VERSION = 1
Const ONLINE_DEFAULT_SERVER = "wss://freedomnet.tech/chess/ws"

Const OL_OFFLINE = 0        ' not connected (or the connection was closed)
Const OL_CONNECTING = 1     ' network connection being set up
Const OL_HANDSHAKE = 2      ' connected, waiting for "welcome"
Const OL_READY = 3          ' greeted: requests can be sent
Const OL_LOST = 4           ' connection failed or broke (see Online_StatusKey)
Const OL_RECONNECTING = 5   ' lost during a game: trying to come back automatically

Type OnlineLobbyEntry
    playerName As String
    kind As String          ' "guest" or "account"
    rating As Long          ' -1 = none
    status As String        ' "available", "waiting", "playing"
End Type

Type OnlineGameSummary
    gameId As String
    whiteName As String
    blackName As String
    opponent As String
    colour As String        ' "w" / "b" (of the player the list belongs to)
    outcome As String       ' "win", "loss", "draw", "aborted"
    result As String
    termination As String
    rated As Boolean
    minutes As Long
    increment As Long
    dateText As String      ' "2026-10-08"
End Type

Type OnlineProfile
    valid As Boolean
    playerName As String
    rating As Long
    provisional As Boolean
    ratedGames As Long
    games As Long
    wins As Long
    losses As Long
    draws As Long
    memberSince As String   ' "2026-10"
    recentCount As Long
    recent(Any) As OnlineGameSummary
End Type

Type OnlineEvent
    kind As String          ' message type ("welcome", "move_accepted", "error", ...) or
                            ' "request_timeout", "connection_lost", "connection_closed", "reconnecting"
    text As String          ' the complete JSON message
    requestId As String     ' request this answers ("" for server events)
    requestType As String   ' type of that request ("move", "login_guest", ...)
    code As String          ' error code for kind = "error"
    message As String       ' English text from the server (log only)
    key As String           ' translation key for connection events
End Type

' Local copy of the current online game (from server messages only).
Type OnlineGame
    active As Boolean       ' a game is shown (also after it ended)
    gameId As String
    seq As Long
    myColor As String       ' "w" / "b"
    whiteName As String
    blackName As String
    whiteRating As Long     ' -1 = unrated (guest)
    blackRating As Long
    rated As Boolean
    initialSec As Long
    incrementSec As Long
    ply As Long
    moves(Any) As String    ' UCI, index 0 = first move
    sans(Any) As String
    initialFen As String
    fen As String
    turn As String
    inCheck As Boolean
    status As String        ' "active", "finished", "aborted"
    result As String
    termination As String
    drawOffer As String     ' "", "w", "b"
    canClaim As Boolean
    whiteMs As LongInt
    blackMs As LongInt
    running As String       ' "w", "b" or ""
    firstMoveMs As LongInt  ' -1 if not applicable
    clockAt As Double       ' Timer when the clock values arrived
    pgn As String           ' after the game
    needResync As Boolean   ' a gap was detected: a game_state request was sent
    opponentAway As Boolean ' the opponent's connection is lost
    awaySince As Double     ' Timer when it was lost (counts towards the grace period)
    graceSec As Long        ' after this the opponent can be claimed as gone
    myBefore As Long        ' rating change of a rated game (-1 = none yet)
    myAfter As Long
End Type

Type OnlineChallenge
    challengeId As String
    playerName As String    ' the other player
    rating As Long          ' -1 = guest
    minutes As Long
    increment As Long
    rated As Boolean
    received As Double      ' Timer
End Type

Type OnlineLeaderEntry
    rank As Long
    playerName As String
    rating As Long
    games As Long
    provisional As Boolean
End Type

' ---- connection ----
Declare Sub Online_SetClient(ByRef clientName As String, ByRef clientVersion As String)
Declare Function Online_Connect(ByRef url As String, ByRef errKey As String) As Boolean
Declare Sub Online_Disconnect()
Declare Function Online_Status() As Long
Declare Function Online_StatusKey() As String     ' translation key; "{1}" = Online_ServerHost()
Declare Function Online_StatusDetail() As String  ' technical detail for the log
Declare Function Online_ServerHost() As String
Declare Function Online_Feature(ByRef featureName As String) As Boolean
' Must be called regularly (each frame); now = Timer.
Declare Sub Online_Update(ByVal now As Double)
Declare Function Online_NextEvent(ByRef ev As OnlineEvent) As Boolean

' ---- requests (return the request id, "" if not connected) ----
Declare Function Online_LoginGuest(ByRef nickname As String) As String
Declare Function Online_QuickMatch(ByVal minutes As Long, ByVal incrementSec As Long, ByVal rated As Boolean) As String
Declare Function Online_CancelMatch() As String
Declare Function Online_SendMove(ByRef uci As String, ByVal claimDraw As Boolean = False) As String
Declare Function Online_Resign() As String
Declare Function Online_OfferDraw() As String
Declare Function Online_AcceptDraw() As String
Declare Function Online_DeclineDraw() As String
Declare Function Online_ClaimDraw() As String
Declare Function Online_Abort() As String
Declare Function Online_RequestGameState() As String
Declare Function Online_Ping() As String

' ---- current game ----
Declare Function Online_Game() As OnlineGame Ptr
' Remaining time (ms) of a side, counted down locally since the last update.
Declare Function Online_ClockMs(ByRef colour As String, ByVal now As Double) As LongInt
Declare Sub Online_ClearGame()

' For tests: how many requests are waiting for an answer.
Declare Function Online_PendingCount() As Long
' For screenshots/tests: handle a server message as if it had arrived.
Declare Sub Online_DebugInject(ByRef text As String, ByVal markReady As Boolean = True)

' ---- player and lobby ----
Declare Function Online_LoggedIn() As Boolean
Declare Function Online_MyName() As String
Declare Function Online_Waiting() As Boolean      ' in the quick-match queue
Declare Function Online_LobbySubscribe() As String
Declare Function Online_LobbyUnsubscribe() As String
Declare Function Online_LobbyCount() As Long      ' entries listed
Declare Function Online_LobbyTotal() As Long      ' players online
Declare Function Online_LobbyEntry(ByVal index As Long) As OnlineLobbyEntry Ptr

' ---- accounts ----
Declare Function Online_Register(ByRef username As String, ByRef password As String) As String
Declare Function Online_Login(ByRef username As String, ByRef password As String) As String
Declare Function Online_Resume(ByRef token As String) As String
Declare Function Online_Logout() As String
Declare Function Online_DeleteAccount(ByRef password As String) As String
Declare Function Online_MyKind() As String        ' "guest", "account" or ""
Declare Function Online_MyRating() As Long        ' -1 for guests
Declare Function Online_MyProvisional() As Boolean
Declare Function Online_SessionToken() As String  ' of the current login
' Profile ("" = own) and own match history (20 per page).
Declare Function Online_RequestProfile(ByRef username As String) As String
Declare Function Online_RequestHistory(ByVal offset As Long) As String
Declare Function Online_RequestGameRecord(ByRef gameId As String) As String
Declare Function Online_Profile() As OnlineProfile Ptr
Declare Function Online_HistoryCount() As Long
Declare Function Online_HistoryOffset() As Long
Declare Function Online_HistoryEntry(ByVal index As Long) As OnlineGameSummary Ptr

' ---- challenges, leaderboard, reconnection ----
Declare Function Online_Challenge(ByRef opponent As String, ByVal minutes As Long, _
                                  ByVal incrementSec As Long, ByVal rated As Boolean) As String
Declare Function Online_ChallengeAccept(ByRef challengeId As String) As String
Declare Function Online_ChallengeDecline(ByRef challengeId As String) As String
Declare Function Online_ChallengeCancel(ByRef challengeId As String) As String
Declare Function Online_IncomingCount() As Long
Declare Function Online_Incoming(ByVal index As Long) As OnlineChallenge Ptr
Declare Function Online_Outgoing() As OnlineChallenge Ptr      ' challengeId = "" if none
Declare Function Online_ClaimAbandonment(ByVal win As Boolean) As String
Declare Function Online_RequestLeaderboard(ByVal offset As Long) As String
Declare Function Online_LeaderCount() As Long
Declare Function Online_LeaderTotal() As Long
Declare Function Online_LeaderOffset() As Long
Declare Function Online_LeaderEntry(ByVal index As Long) As OnlineLeaderEntry Ptr
Declare Function Online_Reconnecting() As Boolean

' ---- checks shared by the screens and the tests ----
Declare Function Online_ValidNickname(ByRef nick As String) As Boolean    ' 3-16 of A-Z a-z 0-9 _
Declare Function Online_ValidUsername(ByRef u As String) As Boolean       ' as above, not starting with "Guest"
