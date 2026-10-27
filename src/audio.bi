' audio.bi - optional sound effects and music through BASS (loaded at run time).
' All sounds are synthesised by the program; missing BASS or audio devices are
' not errors - the game simply stays silent.
#pragma once

Const SND_MOVE = 0
Const SND_CAPTURE = 1
Const SND_CHECK = 2
Const SND_CASTLE = 3
Const SND_GAMEEND = 4
Const SND_ILLEGAL = 5
Const SND_SUCCESS = 6
Const SND_MISTAKE = 7
Const SND_CLICK = 8
Const SND_PROMOTE = 9
Const SND_COUNT = 10

Declare Function Audio_Init(ByRef resDir As String, ByRef dataDir As String) As Boolean
Declare Sub Audio_Shutdown()
Declare Sub Audio_Play(ByVal id As Long)
Declare Sub Audio_Apply(ByVal soundOn As Long, ByVal soundVol As Long, ByVal musicOn As Long, ByVal musicVol As Long)
Declare Function Audio_Available() As Boolean
Declare Function Audio_StatusKey() As String
Declare Sub Audio_Update()
Declare Function Audio_MakeWav(samples() As Short, ByVal n As Long, ByVal rate As Long) As String
