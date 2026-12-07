' Chess Teacher / מורה לשחמט - main program
' A personal chess course and training program (FreeBASIC, SDL2, optional BASS audio).
'
' Command line:
'   chessteacher                      normal start
'   chessteacher --data DIR           use DIR for settings and progress
'   chessteacher --screenshots DIR    render test screens to DIR/*.bmp without a window
#include once "src/app.bi"
#include once "dir.bi"

#include "src/app_common.bas"
#include "src/app_engine.bas"
#include "src/scr_menu.bas"
#include "src/play_tutor.bas"
#include "src/scr_ai.bas"
#include "src/scr_play.bas"
#include "src/scr_setup.bas"
#include "src/scr_settings.bas"
#include "src/scr_help.bas"
#include "src/scr_engine.bas"
#include "src/scr_learn.bas"
#include "src/scr_report.bas"
#include "src/scr_today.bas"
#include "src/scr_progress.bas"
#include "src/scr_games.bas"
#include "src/scr_tourney.bas"
#include "src/scr_online.bas"

Sub App_Frame()
    ' arrow keys move between buttons on list-like screens
    If gScreen = SCR_MENU OrElse gScreen = SCR_HELP Then
        For i As Long = 0 To gIn.keyN - 1
            If gIn.keys(i) = KEY_DOWN Then gIn.keys(i) = KEY_TAB: gIn.keyMods(i) = 0
            If gIn.keys(i) = KEY_UP Then gIn.keys(i) = KEY_TAB: gIn.keyMods(i) = KM_SHIFT
        Next
    End If
    Ui_BeginFrame(gCv, gIn, gNow, gSet.uiScale, gSet.textScale, App_Rtl())
    App_Background()
    If gScreen <> SCR_PLAY AndAlso gScreen <> SCR_ENGINE Then EngMgr_Poll(gNow)
    ' online play: messages are handled on every screen, so games and challenges are never missed
    Online_Pump()
    Select Case gScreen
    Case SCR_PLAY: Play_Frame()
    Case SCR_SETTINGS: Settings_Frame()
    Case SCR_SETUP: Setup_Frame()
    Case SCR_HELP: Help_Frame()
    Case SCR_ENGINE: Engine_Frame()
    Case SCR_COURSE: Course_Frame()
    Case SCR_LESSON: LessonPlayer_Frame()
    Case SCR_REPORT: Report_Frame()
    Case SCR_TODAY: Today_Frame()
    Case SCR_PROGRESS: Progress_Frame()
    Case SCR_GAMES: FamousList_Frame()
    Case SCR_GAMEVIEW: FamousView_Frame()
    Case SCR_TOURNEYS: TourneyList_Frame()
    Case SCR_TOURNEYVIEW: TourneyView_Frame()
    Case SCR_AISET: AiSettings_Frame()
    Case SCR_ONLINE: OnlineLobby_Frame()
    Case SCR_ONLINEGAME: OnlineGame_Frame()
    Case SCR_ONLINEPROFILE: OnlineProfile_Frame()
    Case SCR_ONLINELEADERS: OnlineLeaders_Frame()
    Case Else: Menu_Frame()
    End Select
    ' global shortcuts
    If Ui_KeyPressed(KEY_F11, -1) AndAlso gHeadless = 0 Then
        gSet.fullscreen = IIf(Plat_IsFullscreen(), 0, 1)
        Plat_SetFullscreen(gSet.fullscreen)
        App_SaveSettings()
    End If
    If Ui_KeyPressed(KEY_F1, -1) Then App_Go(SCR_HELP)
    If Ui_KeyPressed(Asc("q"), KM_CTRL) Then gQuitReq = 1
    Ui_EndFrame()
End Sub

' ---------------- headless screenshots ----------------

Sub Shot(ByRef dirPath As String, ByRef nm As String, ByVal w As Long, ByVal h As Long)
    Cv_Create(gCv, w, h)
    gIn.keyN = 0: gIn.mPressed = 0: gIn.mReleased = 0: gIn.mx = -100: gIn.my = -100
    ' two frames: the first fills layout caches; the audit looks at the second
    App_Frame()
    Txt_AuditReset()
    App_Frame()
    ' layout audit: cut texts and unreachable widgets of this screen
    If Txt_AuditCount() > 0 Then
        Dim As Long af = FreeFile
        Open Path_Join(dirPath, "audit.txt") For Append As #af
        For k As Long = 0 To Txt_AuditCount() - 1
            Print #af, nm & ": " & Txt_AuditItem(k)
        Next
        Close #af
    End If
    Dim As String f = Path_Join(dirPath, nm & ".bmp")
    If Cv_SaveBMP(gCv, f) Then Print "wrote " & f Else Print "FAILED " & f
End Sub

Sub PlayMoves(ByRef moves As String)
    Dim As String ms = moves & " "
    Dim As Long i = 1
    While i <= Len(ms)
        Dim As Long j = InStr(i, ms, " ")
        Dim As String mv = Mid(ms, i, j - i)
        i = j + 1
        If mv = "" Then Continue While
        Dim As ChMove m
        If Mv_FromSAN(*Game_Pos(gPlay.g), mv, m) Then Play_DoMove(m, 0) Else Print "bad move " & mv
    Wend
End Sub

' runs frames in real time (engine replies arrive asynchronously)
Sub RunFrames(ByVal seconds As Double, ByVal w As Long, ByVal h As Long)
    Cv_Create(gCv, w, h)
    Dim As Double t0 = Timer
    While Timer - t0 < seconds
        gNow = Timer
        App_Frame()
        Sleep 20, 1
    Wend
End Sub

Sub WaitEngineMove(ByVal ply As Long, ByVal w As Long, ByVal h As Long)
    Dim As Double t0 = Timer
    While Game_Ply(gPlay.g, Game_MainlineEnd(gPlay.g)) < ply AndAlso Timer - t0 < 15
        RunFrames(0.1, w, h)
    Wend
    RunFrames(0.4, w, h)
End Sub

Sub RunScreenshots(ByRef dirPath As String, ByVal w As Long, ByVal h As Long)
    gHeadless = 1
    gNow = 1000
    For L As Long = 0 To 1
        gSet.lang = L
        App_ApplySettings()
        gUi.toastMsg = ""
        Dim As String sfx = "_" & I18n_Code(L) & "_" & w & "x" & h
        gScreen = SCR_MENU: menuHasAutosave = 0
        Shot(dirPath, "menu" & sfx, w, h)
        gScreen = SCR_PLAY
        gSet.clockBaseMin = 10: gSet.clockIncSec = 5
        Play_StartNew(PM_LOCAL, "")
        Shot(dirPath, "play_start" & sfx, w, h)
        PlayMoves("e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O Be7 Re1 b5 Bb3 d6 c3 O-O h3 Nb8 d4 Nbd7 Nbd2 Bb7 Bc2 Re8 Nf1 Bf8 Ng3 g6 Bg5 h6 Bxh6 Bxh6 Qd2 Bg7 Qg5")
        gPlay.bv.sel = Sq_Parse("g7")
        Shot(dirPath, "play_middlegame" & sfx, w, h)
        ' check, game over dialog
        Play_StartNew(PM_LOCAL, "")
        PlayMoves("f3 e5 g4 Qh4")
        Shot(dirPath, "play_gameover" & sfx, w, h)
        ' promotion picker
        Play_StartNew(PM_LOCAL, "4k3/1P6/8/8/8/8/6K1/8 w - - 0 1")
        gPlay.bv.promoPending = 1: gPlay.bv.promoFrom = Sq_Parse("b7"): gPlay.bv.promoTo = Sq_Parse("b8")
        Shot(dirPath, "play_promotion" & sfx, w, h)
        gPlay.bv.promoPending = 0
        ' analysis with variations and comments
        Play_StartNew(PM_ANALYSIS, "")
        Dim As String e
        Play_LoadText("[Event ""Test""]" & !"\n\n" & "1.e4 e5 2.Nf3 (2.f4 exf4 3.Bc4 {King's Gambit, Bishop's Gambit}) 2...Nc6 3.Bb5 {The Ruy Lopez} a6 (3...Nf6 4.O-O) 4.Ba4 *", 1)
        Game_GoStart(gPlay.g): Game_Forward(gPlay.g): Game_Forward(gPlay.g): Game_Forward(gPlay.g)
        Play_SyncLastMove()
        Shot(dirPath, "play_analysis" & sfx, w, h)
        gUi.toastMsg = ""
        ' engine analysis
        gPlay.anaOn = 1: gPlay.anaConfigured = 0
        RunFrames(2.5, w, h)
        Shot(dirPath, "play_engineanalysis" & sfx, w, h)
        gPlay.anaOn = 0
        RunFrames(0.3, w, h)
        ' a game against the computer (level 3, human White)
        gSet.oppLevel = 3: gSet.oppColor = 0
        gSet.clockBaseMin = 0
        Play_StartNew(PM_ENGINE, "")
        PlayMoves("e4")
        WaitEngineMove(2, w, h)
        PlayMoves("Nf3")
        WaitEngineMove(4, w, h)
        gUi.toastMsg = ""
        Shot(dirPath, "play_vscomputer" & sfx, w, h)
        ' teaching mode: guided notes, then a blunder warning
        gSet.assist = ASSIST_GUIDED
        Play_StartNew(PM_ENGINE, "r1bqkbnr/pppp1ppp/2n5/4p2Q/4P3/8/PPPP1PPP/RNB1KBNR w KQkq - 2 3")
        RunFrames(2.0, w, h)
        gPlay.tutHintLevel = 1
        RunFrames(0.3, w, h)
        Shot(dirPath, "play_guided" & sfx, w, h)
        gPlay.tutHintLevel = 0
        PlayMoves("Qxf7+")
        Dim As Double tw0 = Timer
        While gPlay.dlg <> DLG_TUTORWARN AndAlso Timer - tw0 < 10
            RunFrames(0.1, w, h)
        Wend
        Shot(dirPath, "play_tutorwarning" & sfx, w, h)
        gPlay.dlg = DLG_NONE
        gSet.assist = ASSIST_HINTS
        ' new-game dialog with computer options
        NewGame_Open(PM_ENGINE)
        gPlay.dlg = DLG_NEWOPTS
        Shot(dirPath, "dialog_newgame" & sfx, w, h)
        gPlay.dlg = DLG_NONE
        ' course and lessons
        Course_EnsureLoaded()
        gScreen = SCR_COURSE
        Shot(dirPath, "course" & sfx, w, h)
        gScreen = SCR_LESSON
        Lesson_Open(Course_FindLesson("A5"), 1)
        lr.found = "b3 c6 ": lr.feedback = TrF("les.squaresleft", "6"): lr.fbKind = 1
        Shot(dirPath, "lesson_square" & sfx, w, h)
        Lesson_Open(Course_FindLesson("B1"), 2)
        Dim As ChMove wm
        Mv_FromUCI(lr.p, "d4c5", wm)
        Step_UserMove(wm)
        Shot(dirPath, "lesson_wrongmove" & sfx, w, h)
        Lesson_Open(Course_FindLesson("A10"), 3)
        Shot(dirPath, "lesson_choice" & sfx, w, h)
        Lesson_Open(Course_FindLesson("A2"), 0)
        For k As Long = 0 To Course_Lesson(lr.lesson)->stepCount - 1: lr.points(k) = IIf(k = 3, 0.5, 1): Next
        Lesson_Finish()
        Shot(dirPath, "lesson_summary" & sfx, w, h)
        ' play-out exercise: the ladder mate, learner moves taken from the hint (engine suggestion)
        Lesson_Open(Course_FindLesson("F3"), 1)
        RunFrames(0.5, w, h)
        Shot(dirPath, "lesson_play" & sfx, w, h)
        If L = 0 Then
            Dim As Double tp0 = Timer
            While lr.solved = 0 AndAlso lr.playOver = 0 AndAlso Timer - tp0 < 90
                If lr.p.side = lr.playSide AndAlso lr.playThinking = 0 Then
                    Dim As ChMove hm
                    If lr.playHint <> "" AndAlso Mv_FromUCI(lr.p, lr.playHint, hm) Then
                        Step_UserMove(hm)
                    Else
                        lr.hintLevel = 2: Play_Request(2)
                    End If
                End If
                RunFrames(0.05, w, h)
            Wend
            Print "play-out F3: solved=" & lr.solved & " moves=" & lr.playMoves & " over=" & lr.playOver
            RunFrames(0.6, w, h)
            Shot(dirPath, "lesson_play_done" & sfx, w, h)
        End If
        ' tournaments: a round-robin with two rounds played, and a knockout
        gScreen = SCR_TOURNEYS
        tListN = -1
        Shot(dirPath, "tourney_list" & sfx, w, h)
        If L = 0 Then
            Dim As String tids(0 To 4)
            Dim As Long tno = PickOpponents(tids(), 5, 1)
            Tour_Create(tCur, "shot_rr", "Spring tournament", TF_RR, tids(), tno, 1100, 77)
            tCur.timeBase = 10: tCur.timeInc = 5
            For k As Long = 1 To 2
                Dim As Long tg0 = Tour_NextLearnerGame(tCur)
                If tg0 >= 0 Then Tour_SetResult(tCur, tg0, IIf(k = 1, IIf(tCur.games(tg0).white = 0, "1-0", "0-1"), "1/2-1/2"), "")
            Next
            Tour_Save(tCur, TDir())
            tListN = -1
        End If
        Tour_Load(Path_Join(TDir(), "shot_rr.dat"), tCur): tLoaded = 1
        gScreen = SCR_TOURNEYVIEW
        Shot(dirPath, "tourney_view" & sfx, w, h)
        ' the learner's next game through the real path: start, resign, game over -> tournament file
        If L = 0 Then
            Dim As Long tgi = Tour_NextLearnerGame(tCur)
            If tgi >= 0 Then
                Tourney_PlayGame(tgi)
                RunFrames(0.5, w, h)
                Game_SetResult(gPlay.g, TERM_RESIGN, gPlay.humanSide)
                RunFrames(0.5, w, h)
                Shot(dirPath, "tourney_gameover" & sfx, w, h)
                gPlay.dlg = DLG_NONE
                Dim As Tournament tchk
                Tour_Load(Path_Join(TDir(), "shot_rr.dat"), tchk)
                Print "tournament game " & tgi & ": result '" & tchk.games(tgi).result & "', current round " & Tour_CurrentRound(tchk) & ", learner place " & Tour_LearnerPlace(tchk)
            End If
        End If
        ' famous games: list, replay with a note, guess mode with a question
        gScreen = SCR_GAMES
        famSel = 2
        Shot(dirPath, "famous_list" & sfx, w, h)
        Famous_Open(Famous_Find("opera"), 0)
        gScreen = SCR_GAMEVIEW
        For k As Long = 1 To 19: FamStep(1): Next
        Shot(dirPath, "famous_replay" & sfx, w, h)
        Famous_Open(Famous_Find("opera"), 1)
        For k As Long = 1 To 22: FamStep(1): Next
        Shot(dirPath, "famous_question" & sfx, w, h)
        famAnswered &= "12w|"
        FamStep(2)
        Shot(dirPath, "famous_guess" & sfx, w, h)
        ' game report (Legal's mate; the learner played Black)
        Dim As ChGame rg
        Dim As String rem1
        Pgn_ParseOne("[White ""Computer (level 3)""]" & !"\n" & "[Black ""Learner""]" & !"\n\n" & "1.e4 e5 2.Nf3 d6 3.Bc4 Bg4 4.Nc3 g6 5.Nxe5 Bxd1 6.Bxf7+ Ke7 7.Nd5# 1-0", rg, rem1)
        repSpeed = 0
        Report_Open(rg, CLR_BLACK, "")
        gScreen = SCR_REPORT
        Dim As Double tr0 = Timer
        While repJob.state <> ANA_DONE AndAlso repJob.state <> ANA_FAILED AndAlso Timer - tr0 < 40
            RunFrames(0.2, w, h)
        Wend
        For k As Long = 0 To repJob.moveN - 1
            If repJob.moves(k).san = "Bxd1" Then repSel = k
        Next
        gUi.toastMsg = ""
        Shot(dirPath, "report" & sfx, w, h)
        repSel = -1
        ' AI tutor screens (local Ollama provider: no key store or network is touched; sample answer)
        Dim As AiConfig aiSave = gSet.ai
        gSet.ai.enabled = 1: gSet.ai.provider = AIP_OLLAMA: gSet.ai.consent(AIP_OLLAMA) = 1
        gScreen = SCR_AISET
        Shot(dirPath, "ai_settings" & sfx, w, h)
        If repJob.moveN > 0 Then
            gScreen = SCR_REPORT
            For k As Long = 0 To repJob.moveN - 1
                If repJob.moves(k).san = "Bxd1" Then repSel = k
            Next
            Dim As AiContext acx
            Dim As AnaMove Ptr amx = @repJob.moves(repSel)
            acx.fen = Pos_ToFEN(repG.nodes(repG.nodes(amx->node).parent).pos)
            acx.playedMove = amx->moveNo & amx->san: acx.bestLine = amx->bestLine
            acx.evalText = "+2.10": acx.learnerSide = 1
            AiAsk_Open(acx)
            aiAnswer = IIf(L = 1, "המסע `Bxd1` לוקח את המלכה, אבל משאיר את המלך השחור בלי הגנה: אחרי `Bxf7+ Ke7 Nd5#` לבן נותן מט. **קודם** בדקו את השחים של היריב.", "`Bxd1` wins the queen, but leaves the black king without defenders: after `Bxf7+ Ke7 Nd5#` White mates. **First** check your opponent's checks.")
            Shot(dirPath, "ai_ask" & sfx, w, h)
            aiAskOpen = 0
            repSel = -1
        End If
        gSet.ai = aiSave
        ' daily plan and progress, with some history
        If L = 0 Then
            Prog_LessonFinished("A1", 100): Prog_LessonFinished("A2", 90): Prog_LessonFinished("A3", 75)
            Prog_LessonFinished("B2", 60)
            Prog_Get("A2")->dueDay = Prog_Today()
            Prog_Missed("A3", 2): Prog_MissedAt(Prog_MissedCount() - 1)->day = Prog_Today() - 3
            Hist_Add("lesson", "A1", "100"): Hist_Add("lesson", "A2", "90"): Hist_Add("lesson", "A3", "75")
            Hist_Add("game", "engine 2 white", "win", "")
            Hist_Add("mistake", "hanging", "game"): Hist_Add("mistake", "hanging", "game"): Hist_Add("mistake", "fork", "game")
            Hist_Add("puzzles", "4", "88")
            gSet.studyMinutes = 30
            Plan_Build(30)
        End If
        gScreen = SCR_TODAY
        todayMinIdx = -1
        Shot(dirPath, "today" & sfx, w, h)
        For k As Long = 0 To gPlan.n - 1
            If gPlan.items(k).kind = PI_PUZZLES Then Drill_Open(k): Exit For
        Next
        gScreen = SCR_LESSON
        Shot(dirPath, "lesson_drill" & sfx, w, h)
        For k As Long = 0 To gPlan.n - 1
            If gPlan.items(k).kind = PI_DRILL Then Drill_Open(k): Exit For
        Next
        Shot(dirPath, "lesson_openingdrill" & sfx, w, h)
        gScreen = SCR_PROGRESS
        Shot(dirPath, "progress" & sfx, w, h)
        ' online play with canned server messages (no network is used)
        Online_ShotLobby()
        gScreen = SCR_ONLINE
        Shot(dirPath, "online_lobby" & sfx, w, h)
        Online_ShotDialog(OD_GUEST)
        Shot(dirPath, "online_guest" & sfx, w, h)
        Online_ShotDialog(OD_LOGIN)
        Shot(dirPath, "online_login" & sfx, w, h)
        Online_ShotDialog(OD_REGISTER)
        Shot(dirPath, "online_register" & sfx, w, h)
        Online_ShotDialog(OD_CHALLENGE)
        Shot(dirPath, "online_challenge" & sfx, w, h)
        Online_ShotGame(0)
        gScreen = SCR_ONLINEGAME
        Shot(dirPath, "online_game" & sfx, w, h)
        Online_ShotGame(1)
        Shot(dirPath, "online_gameover" & sfx, w, h)
        Online_ShotProfile()
        gScreen = SCR_ONLINEPROFILE
        Shot(dirPath, "online_profile" & sfx, w, h)
        Online_ShotLeaders()
        gScreen = SCR_ONLINELEADERS
        Shot(dirPath, "online_leaders" & sfx, w, h)
        Online_ShotReset()
        ' engine settings
        gScreen = SCR_ENGINE
        RunFrames(0.3, w, h)
        Shot(dirPath, "engine" & sfx, w, h)
        gScreen = SCR_SETUP
        Setup_FromPos(*Game_Pos(gPlay.g))
        Shot(dirPath, "setup" & sfx, w, h)
        gScreen = SCR_SETTINGS
        Shot(dirPath, "settings" & sfx, w, h)
        gScreen = SCR_HELP
        Shot(dirPath, "help" & sfx, w, h)
    Next
    EngMgr_Shutdown()
End Sub

' ---------------- main ----------------

Dim As String dataOverride, shotDir
Dim As Long shotW = 1366, shotH = 768, shotUi = 0, shotText = 0
Dim As Long ai = 1
While Len(Command(ai)) > 0
    Select Case Command(ai)
    Case "--data"
        ai += 1: dataOverride = Command(ai)
    Case "--uiscale"
        ai += 1: shotUi = ValInt(Command(ai))
    Case "--textscale"
        ai += 1: shotText = ValInt(Command(ai))
    Case "--screenshots"
        ai += 1: shotDir = Command(ai)
        If InStr(Command(ai + 1), "x") > 0 Then
            ai += 1
            shotW = ValInt(Command(ai)): shotH = ValInt(Mid(Command(ai), InStr(Command(ai), "x") + 1))
        End If
    End Select
    ai += 1
Wend
If shotDir <> "" Then dataOverride = shotDir

Ch_Init()
App_InitPaths(dataOverride)
gSettingsFile = Path_Join(App_DataDir(), "settings.ini")
Prog_Init(Path_Join(App_DataDir(), "progress.dat"))
If Prog_Load() = 1 Then Log_Msg("progress restored from the backup copy")
Hist_Init(Path_Join(App_DataDir(), "history.dat"))
If Hist_Load() = 1 Then Log_Msg("history restored from the backup copy")
Plan_Init(Path_Join(App_DataDir(), "plan.dat"))
Plan_Load()
Settings_Load(gSettingsFile)
Dim As String resDir = App_ResDir()
' first-run check: the program cannot work without its data files (a broken unpack or wrong folder)
Scope
    Dim As String need(0 To 3) = {"data/lang/en.txt", "data/lang/he.txt", "data/course", "data/games"}
    Dim As String miss
    For k As Long = 0 To 3
        Dim As String p = Path_Join(resDir, need(k))
        If Not File_Exists(p) AndAlso Not Dir_Exists(p) Then miss &= " " & need(k)
    Next
    If miss <> "" Then
        Dim As String msg = "Chess Teacher cannot start: files are missing next to the program (" & resDir & "):" & miss & ". Unpack the whole archive again."
        Log_Msg(msg)
        Print msg
        If shotDir = "" Then Plat_ErrorBox("Chess Teacher", msg)
        End 1
    End If
End Scope
If Not I18n_Load(Path_Join(Path_Join(resDir, "data"), "lang")) Then Log_Msg("translation files missing or incomplete")
If Not Txt_Init(Path_Join(resDir, "fonts")) Then
    Dim As String msg = "Chess Teacher cannot start: the font files are missing from " & Path_Join(resDir, "fonts")
    Log_Msg(msg)
    Print msg
    If shotDir = "" Then Plat_ErrorBox("Chess Teacher", msg)
    End 1
End If
Ui_Init()
Tut_LoadOpenings(Path_Join(Path_Join(Path_Join(resDir, "data"), "openings"), "plans.txt"))
Course_EnsureLoaded()
Famous_EnsureLoaded()
Scope
    Dim As String pem
    If Not Prof_Load(Path_Join(Path_Join(resDir, "data"), "opponents.txt"), pem) Then Log_Msg("opponent profiles: " & pem)
End Scope

If shotDir <> "" Then
    Dir_Make(shotDir)
    If shotUi > 0 Then gSet.uiScale = shotUi
    If shotText > 0 Then gSet.textScale = shotText
    Txt_AuditEnable(1)
    RunScreenshots(shotDir, shotW, shotH)
    Txt_Shutdown()
    End 0
End If

Audio_Init(resDir, App_DataDir())
App_ApplySettings()
If Not Plat_Init(Tr("app.title"), gSet.winW, gSet.winH, gSet.fullscreen) Then
    Log_Msg("could not open the window (SDL2)")
    Print "Chess Teacher: could not open a window (SDL2)."
    End 1
End If
Plat_SetTitle(Tr("app.title"))
Plat_SetIcon(Path_Join(Path_Join(resDir, "data"), "icon.bmp"))
Dim As Long ww = gSet.winW, wh = gSet.winH
Plat_GetSize(ww, wh)
Cv_Create(gCv, ww, wh)
Dim As Long waitMs = 0
Do
    Plat_Poll(gIn, waitMs)
    gNow = Plat_Time()
    If gIn.quit Then gQuitReq = 1
    If gIn.resized Then
        Plat_GetSize(ww, wh)
        If ww <> gCv.w OrElse wh <> gCv.h Then Cv_Create(gCv, ww, wh)
        If Plat_IsFullscreen() = 0 Then gSet.winW = ww: gSet.winH = wh
    End If
    App_Frame()
    ' typed text (SDL_TEXTINPUT, any keyboard layout or IME) only while a text field has the focus
    Static As Long textOn = 0
    If gUi.textFocus <> textOn Then textOn = gUi.textFocus: Plat_TextInput(textOn)
    Plat_Present(gCv)
    Audio_Update()
    If gQuitReq Then Exit Do
    ' idle politely: redraw often only while something moves or the clock runs
    waitMs = IIf(gUi.anim, 15, 250)
Loop
Play_Autosave()
App_SaveSettings()
Prog_Save()
Hist_Save()
Plan_Save()
' an AI request still running is abandoned (its thread ends with the timeout or the program)
If gAiJob.state = AI_RUNNING Then Ai_Cancel(gAiJob)
' leave the online server politely (a running game stays on the server for its grace period)
Online_Disconnect()
Net_Shutdown()
EngMgr_Shutdown()
Audio_Shutdown()
Plat_Shutdown()
Txt_Shutdown()
End 0
