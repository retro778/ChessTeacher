' settings.bas - load/save preferences
#include once "settings.bi"
#include once "storage.bi"
#include once "i18n.bi"

Dim Shared gSet As AppSettings

Sub Settings_Defaults(ByRef s As AppSettings)
    s.lang = LANG_EN
    s.theme = 0
    s.style = 0
    s.boardPal = 0
    s.pieceSet = 0
    s.uiScale = 100
    s.textScale = 100
    s.showCoords = 1
    s.showLast = 1
    s.showLegal = 1
    s.showArrows = 1
    s.animate = 1
    s.figurines = 0
    s.soundVol = 70
    s.musicVol = 35
    s.soundOn = 1
    s.musicOn = 0
    s.winW = 1280
    s.winH = 760
    s.fullscreen = 0
    s.assist = ASSIST_HINTS
    s.studyMinutes = 20
    s.adaptLevel = 1
    s.clockBaseMin = 0
    s.clockIncSec = 0
    s.enginePath = ""
    s.engineMode = 0
    s.engineThreads = 1
    s.engineHashMB = 32
    s.engineMoveMs = 2000
    s.anaLines = 3
    s.oppLevel = 3
    s.oppColor = 0
    s.playerName = ""
    Ai_Defaults(s.ai)
    s.autoQueen = 0
    s.onlineServer = "wss://freedomnet.tech/chess/ws"
    s.onlineNick = ""
    s.onlineUser = ""
    s.onlineMinIdx = 2
    s.onlineIncIdx = 0
End Sub

Function Ini_Get(ByRef content As String, ByRef key As String, ByRef def As String) As String
    Dim As String c = !"\n" & content
    Dim As Long p = InStr(c, !"\n" & key & "=")
    If p = 0 Then Return def
    p += Len(key) + 2
    Dim As Long e = InStr(p, c, !"\n")
    If e = 0 Then e = Len(c) + 1
    Dim As String v = Mid(c, p, e - p)
    If Right(v, 1) = !"\r" Then v = Left(v, Len(v) - 1)
    Return v
End Function

Private Function IniInt(ByRef c As String, ByRef k As String, ByVal def As Long, ByVal lo As Long, ByVal hi As Long) As Long
    Dim As String v = Ini_Get(c, k, "")
    If v = "" Then Return def
    Dim As Long n = ValInt(v)
    If n < lo OrElse n > hi Then Return def
    Return n
End Function

Function Settings_Load(ByRef path As String) As Boolean
    Settings_Defaults(gSet)
    Dim As String c
    If Store_ReadChecked(path, c) < 0 Then
        ' a hand-edited file without checksum is still accepted
        If Not File_ReadAll(path, c) Then Return False
    End If
    With gSet
        .lang = I18n_FromCode(Ini_Get(c, "language", "en"))
        .theme = IniInt(c, "theme", .theme, 0, 1)
        .style = IniInt(c, "style", .style, 0, 2)
        .boardPal = IniInt(c, "board_palette", .boardPal, 0, 7)
        .pieceSet = IniInt(c, "piece_set", .pieceSet, 0, 3)
        .uiScale = IniInt(c, "ui_scale", .uiScale, 70, 200)
        .textScale = IniInt(c, "text_scale", .textScale, 80, 170)
        .showCoords = IniInt(c, "show_coordinates", .showCoords, 0, 1)
        .showLast = IniInt(c, "show_last_move", .showLast, 0, 1)
        .showLegal = IniInt(c, "show_legal_moves", .showLegal, 0, 1)
        .showArrows = IniInt(c, "show_arrows", .showArrows, 0, 1)
        .animate = IniInt(c, "animate", .animate, 0, 1)
        .figurines = IniInt(c, "figurines", .figurines, 0, 1)
        .soundVol = IniInt(c, "sound_volume", .soundVol, 0, 100)
        .musicVol = IniInt(c, "music_volume", .musicVol, 0, 100)
        .soundOn = IniInt(c, "sound_on", .soundOn, 0, 1)
        .musicOn = IniInt(c, "music_on", .musicOn, 0, 1)
        .winW = IniInt(c, "window_width", .winW, 800, 8000)
        .winH = IniInt(c, "window_height", .winH, 560, 8000)
        .fullscreen = IniInt(c, "fullscreen", .fullscreen, 0, 1)
        .assist = IniInt(c, "assistance", .assist, 0, 3)
        .studyMinutes = IniInt(c, "study_minutes", .studyMinutes, 10, 60)
        .adaptLevel = IniInt(c, "adapt_level", .adaptLevel, 0, 1)
        .clockBaseMin = IniInt(c, "clock_minutes", .clockBaseMin, 0, 180)
        .clockIncSec = IniInt(c, "clock_increment", .clockIncSec, 0, 60)
        .enginePath = Ini_Get(c, "engine_path", "")
        .engineMode = IniInt(c, "engine_mode", .engineMode, 0, 2)
        .engineThreads = IniInt(c, "engine_threads", .engineThreads, 1, 64)
        .engineHashMB = IniInt(c, "engine_hash_mb", .engineHashMB, 1, 4096)
        .engineMoveMs = IniInt(c, "engine_move_ms", .engineMoveMs, 100, 60000)
        .anaLines = IniInt(c, "analysis_lines", .anaLines, 1, 5)
        .oppLevel = IniInt(c, "opponent_level", .oppLevel, 1, 10)
        .oppColor = IniInt(c, "opponent_color", .oppColor, 0, 2)
        .playerName = Ini_Get(c, "player_name", "")
        .onlineServer = Ini_Get(c, "online_server", .onlineServer)
        If .onlineServer = "" Then .onlineServer = "wss://freedomnet.tech/chess/ws"
        .onlineNick = Ini_Get(c, "online_nickname", "")
        .onlineUser = Ini_Get(c, "online_user", "")
        .onlineMinIdx = IniInt(c, "online_minutes", .onlineMinIdx, 0, 4)
        .onlineIncIdx = IniInt(c, "online_increment", .onlineIncIdx, 0, 3)
        .ai.enabled = IniInt(c, "ai_enabled", .ai.enabled, 0, 1)
        .ai.provider = IniInt(c, "ai_provider", .ai.provider, 0, AIP_COUNT - 1)
        .ai.timeoutSec = IniInt(c, "ai_timeout", .ai.timeoutSec, 10, 600)
        For p As Long = 0 To AIP_COUNT - 1
            .ai.model(p) = Ini_Get(c, "ai_model_" & Ai_ProviderId(p), .ai.model(p))
            .ai.baseUrl(p) = Ini_Get(c, "ai_url_" & Ai_ProviderId(p), .ai.baseUrl(p))
            .ai.consent(p) = IniInt(c, "ai_consent_" & Ai_ProviderId(p), 0, 0, 1)
        Next
        .autoQueen = IniInt(c, "auto_queen", .autoQueen, 0, 1)
    End With
    Return True
End Function

Function Settings_Save(ByRef path As String) As Boolean
    Dim As String c = "# Chess Teacher settings" & !"\n"
    With gSet
        c &= "language=" & I18n_Code(.lang) & !"\n"
        c &= "theme=" & .theme & !"\n"
        c &= "style=" & .style & !"\n"
        c &= "board_palette=" & .boardPal & !"\n"
        c &= "piece_set=" & .pieceSet & !"\n"
        c &= "ui_scale=" & .uiScale & !"\n"
        c &= "text_scale=" & .textScale & !"\n"
        c &= "show_coordinates=" & .showCoords & !"\n"
        c &= "show_last_move=" & .showLast & !"\n"
        c &= "show_legal_moves=" & .showLegal & !"\n"
        c &= "show_arrows=" & .showArrows & !"\n"
        c &= "animate=" & .animate & !"\n"
        c &= "figurines=" & .figurines & !"\n"
        c &= "sound_volume=" & .soundVol & !"\n"
        c &= "music_volume=" & .musicVol & !"\n"
        c &= "sound_on=" & .soundOn & !"\n"
        c &= "music_on=" & .musicOn & !"\n"
        c &= "window_width=" & .winW & !"\n"
        c &= "window_height=" & .winH & !"\n"
        c &= "fullscreen=" & .fullscreen & !"\n"
        c &= "assistance=" & .assist & !"\n"
        c &= "study_minutes=" & .studyMinutes & !"\n"
        c &= "adapt_level=" & .adaptLevel & !"\n"
        c &= "clock_minutes=" & .clockBaseMin & !"\n"
        c &= "clock_increment=" & .clockIncSec & !"\n"
        c &= "engine_path=" & .enginePath & !"\n"
        c &= "engine_mode=" & .engineMode & !"\n"
        c &= "engine_threads=" & .engineThreads & !"\n"
        c &= "engine_hash_mb=" & .engineHashMB & !"\n"
        c &= "engine_move_ms=" & .engineMoveMs & !"\n"
        c &= "analysis_lines=" & .anaLines & !"\n"
        c &= "opponent_level=" & .oppLevel & !"\n"
        c &= "opponent_color=" & .oppColor & !"\n"
        c &= "player_name=" & .playerName & !"\n"
        c &= "online_server=" & .onlineServer & !"\n"
        c &= "online_nickname=" & .onlineNick & !"\n"
        c &= "online_user=" & .onlineUser & !"\n"
        c &= "online_minutes=" & .onlineMinIdx & !"\n"
        c &= "online_increment=" & .onlineIncIdx & !"\n"
        c &= "ai_enabled=" & .ai.enabled & !"\n"
        c &= "ai_provider=" & .ai.provider & !"\n"
        c &= "ai_timeout=" & .ai.timeoutSec & !"\n"
        For p As Long = 0 To AIP_COUNT - 1
            c &= "ai_model_" & Ai_ProviderId(p) & "=" & .ai.model(p) & !"\n"
            c &= "ai_url_" & Ai_ProviderId(p) & "=" & .ai.baseUrl(p) & !"\n"
            c &= "ai_consent_" & Ai_ProviderId(p) & "=" & .ai.consent(p) & !"\n"
        Next
        c &= "auto_queen=" & .autoQueen & !"\n"
    End With
    Return Store_WriteChecked(path, c)
End Function
