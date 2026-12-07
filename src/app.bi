' app.bi - application-wide state shared by the screens (compiled into the main program)
#pragma once
#include once "rules.bi"
#include once "game.bi"
#include once "pgn.bi"
#include once "gfx.bi"
#include once "text.bi"
#include once "bidi.bi"
#include once "ui.bi"
#include once "boardview.bi"
#include once "platform.bi"
#include once "i18n.bi"
#include once "storage.bi"
#include once "settings.bi"
#include once "theme.bi"
#include once "audio.bi"
#include once "uci.bi"
#include once "opponent.bi"
#include once "course.bi"
#include once "progress.bi"
#include once "tutor.bi"
#include once "analysis.bi"
#include once "history.bi"
#include once "planner.bi"
#include once "backup.bi"
#include once "famous.bi"
#include once "tournament.bi"
#include once "rating.bi"
#include once "ai.bi"
#include once "ai_tutor.bi"
#include once "keystore.bi"
#include once "online.bi"

Const APP_VERSION = "0.10.0"

Const SCR_MENU = 0
Const SCR_PLAY = 1
Const SCR_SETTINGS = 2
Const SCR_SETUP = 3
Const SCR_HELP = 4
Const SCR_ENGINE = 5
Const SCR_COURSE = 6
Const SCR_LESSON = 7
Const SCR_REPORT = 8
Const SCR_TODAY = 9
Const SCR_PROGRESS = 10
Const SCR_GAMES = 11
Const SCR_GAMEVIEW = 12
Const SCR_TOURNEYS = 13
Const SCR_TOURNEYVIEW = 14
Const SCR_AISET = 15
Const SCR_ONLINE = 16
Const SCR_ONLINEGAME = 17
Const SCR_ONLINEPROFILE = 18
Const SCR_ONLINELEADERS = 19

' online play (scr_online.bas)
Declare Sub Online_Enter()
Declare Sub Online_Pump()
Declare Sub Online_ShowProfile(ByRef username As String)

Const PM_LOCAL = 0       ' two players on one computer
Const PM_ANALYSIS = 1    ' free analysis board (variations allowed)
Const PM_ENGINE = 2      ' against the computer

Const DLG_NONE = 0
Const DLG_RESIGN = 1
Const DLG_DRAWOFFER = 2
Const DLG_NEWGAME = 3
Const DLG_GAMEOVER = 4
Const DLG_SAVE = 5
Const DLG_LOAD = 6
Const DLG_QUIT = 7
Const DLG_NEWOPTS = 8
Const DLG_TUTORWARN = 9

Type PlayState
    g As ChGame
    bv As BoardView
    mode As Long
    clock As ChClock
    names(0 To 1) As String
    dlg As Long
    saveName As String
    loadSel As Long
    overShown As Long
    followCur As Long
    active As Long
    newMode As Long
    newClock As Long
    newColor As Long
    newLevel As Long
    ' against the computer
    humanSide As Long
    level As Long
    profile As String        ' opponent profile id ("" = plain level)
    style As Long            ' STYLE_* of the profile
    tourId As String         ' tournament game: tournament id and game index
    tourGame As Long
    engPhase As Long         ' 0 = engine must be configured for this game
    engSearching As Long
    engNode As Long          ' game node the running search belongs to
    engStartAt As Double
    engMove As String        ' chosen move waiting for the short "thinking" pause
    engMoveAt As Double
    rng As ULong
    ' engine analysis on the analysis board
    anaOn As Long
    anaSearching As Long
    anaNode As Long
    anaConfigured As Long
    ' teaching mode (against the computer)
    assist As Long
    newAssist As Long
    tutPhase As Long
    tutNode As Long          ' node the background tutor search belongs to
    tutMoveNode As Long      ' the player's move being checked
    tutBestUci As String
    tutBestPv As String
    tutBestScore As Long     ' player's point of view (centipawns, mate = large)
    tutBaseValid As Long
    tutHintLevel As Long
    tutHintNode As Long
    tutAskSq As Long         ' guided: own piece in danger the player should find
    tutAskDone As Long
    tutNotes As String
    tutNotesNode As Long
    tutLastOpening As String
    warnText As String
    warnLesson As Long
    hintsUsed As Long
End Type

Const TP_IDLE = 0
Const TP_PONDER = 1
Const TP_STOP = 2
Const TP_CHECK = 3
Const TP_WARN = 4
