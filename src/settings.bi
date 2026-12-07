' settings.bi - user preferences (settings.ini in the data directory)
#pragma once
#include once "ai.bi"

' assistance levels in training games
Const ASSIST_GUIDED = 0
Const ASSIST_HINTS = 1
Const ASSIST_INDEPENDENT = 2
Const ASSIST_TOURNAMENT = 3

Type AppSettings
    lang As Long
    theme As Long            ' 0 = light, 1 = dark
    style As Long            ' 0 = Classical, 1 = Romantic, 2 = Modern
    boardPal As Long
    pieceSet As Long
    uiScale As Long          ' percent, 80..160
    textScale As Long        ' percent, 85..150
    showCoords As Long
    showLast As Long
    showLegal As Long
    showArrows As Long
    animate As Long
    figurines As Long        ' show piece symbols instead of letters in move lists
    soundVol As Long         ' 0..100
    musicVol As Long         ' 0..100
    soundOn As Long
    musicOn As Long
    winW As Long
    winH As Long
    fullscreen As Long
    assist As Long
    clockBaseMin As Long     ' 0 = no clock
    clockIncSec As Long
    enginePath As String
    engineMode As Long       ' 0 = automatic, 1 = built-in engine, 2 = external UCI engine
    engineThreads As Long
    engineHashMB As Long
    engineMoveMs As Long     ' thinking time per move at full strength
    anaLines As Long         ' lines shown in engine analysis (MultiPV)
    oppLevel As Long
    oppColor As Long         ' 0 = white, 1 = black, 2 = random
    playerName As String
    autoQueen As Long
    studyMinutes As Long     ' daily plan length: 10, 20, 30 or 60
    adaptLevel As Long       ' suggest the computer level from recent results
    ai As AiConfig           ' optional AI tutor (API keys are never stored here)
    ' online play (the session token of "remember me" is kept in the credential store, never here)
    onlineServer As String   ' wss:// address of the Beginner Chess server
    onlineNick As String     ' guest nickname
    onlineUser As String     ' account name last used
    onlineMinIdx As Long     ' index into ONLINE_MINUTES (3, 5, 10, 15, 30)
    onlineIncIdx As Long     ' index into ONLINE_INCREMENTS (0, 2, 5, 10)
End Type

Extern gSet As AppSettings

Declare Sub Settings_Defaults(ByRef s As AppSettings)
Declare Function Settings_Load(ByRef path As String) As Boolean
Declare Function Settings_Save(ByRef path As String) As Boolean
Declare Function Ini_Get(ByRef content As String, ByRef key As String, ByRef def As String) As String
