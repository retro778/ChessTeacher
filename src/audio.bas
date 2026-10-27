' audio.bas - BASS wrapper with procedurally generated sounds and music
#include once "audio.bi"
#include once "storage.bi"

#ifdef __FB_WIN32__
Type FnInit As Function StdCall(ByVal device As Long, ByVal freq As ULong, ByVal flags As ULong, ByVal win As Any Ptr, ByVal guid As Any Ptr) As Long
Type FnFree As Function StdCall() As Long
Type FnSampleLoad As Function StdCall(ByVal mem As Long, ByVal file As Any Ptr, ByVal offset As ULongInt, ByVal length As ULong, ByVal max As ULong, ByVal flags As ULong) As ULong
Type FnSampleGetChannel As Function StdCall(ByVal handle As ULong, ByVal flags As ULong) As ULong
Type FnStreamCreateFile As Function StdCall(ByVal mem As Long, ByVal file As Any Ptr, ByVal offset As ULongInt, ByVal length As ULongInt, ByVal flags As ULong) As ULong
Type FnChannelPlay As Function StdCall(ByVal handle As ULong, ByVal restart As Long) As Long
Type FnChannelStop As Function StdCall(ByVal handle As ULong) As Long
Type FnChannelSetAttribute As Function StdCall(ByVal handle As ULong, ByVal attrib As ULong, ByVal value As Single) As Long
Type FnChannelIsActive As Function StdCall(ByVal handle As ULong) As ULong
Type FnStreamFree As Function StdCall(ByVal handle As ULong) As Long
#else
Type FnInit As Function Cdecl(ByVal device As Long, ByVal freq As ULong, ByVal flags As ULong, ByVal win As Any Ptr, ByVal guid As Any Ptr) As Long
Type FnFree As Function Cdecl() As Long
Type FnSampleLoad As Function Cdecl(ByVal mem As Long, ByVal file As Any Ptr, ByVal offset As ULongInt, ByVal length As ULong, ByVal max As ULong, ByVal flags As ULong) As ULong
Type FnSampleGetChannel As Function Cdecl(ByVal handle As ULong, ByVal flags As ULong) As ULong
Type FnStreamCreateFile As Function Cdecl(ByVal mem As Long, ByVal file As Any Ptr, ByVal offset As ULongInt, ByVal length As ULongInt, ByVal flags As ULong) As ULong
Type FnChannelPlay As Function Cdecl(ByVal handle As ULong, ByVal restart As Long) As Long
Type FnChannelStop As Function Cdecl(ByVal handle As ULong) As Long
Type FnChannelSetAttribute As Function Cdecl(ByVal handle As ULong, ByVal attrib As ULong, ByVal value As Single) As Long
Type FnChannelIsActive As Function Cdecl(ByVal handle As ULong) As ULong
Type FnStreamFree As Function Cdecl(ByVal handle As ULong) As Long
#endif

Const BASS_ATTRIB_VOL = 2
Const BASS_SAMPLE_LOOP = 4
Const BASS_SAMPLE_OVER_POS = &h30000

Dim Shared As Any Ptr bassLib
Dim Shared As FnInit pInit
Dim Shared As FnFree pFree
Dim Shared As FnSampleLoad pSampleLoad
Dim Shared As FnSampleGetChannel pSampleGetChannel
Dim Shared As FnStreamCreateFile pStreamCreateFile
Dim Shared As FnChannelPlay pChannelPlay
Dim Shared As FnChannelStop pChannelStop
Dim Shared As FnChannelSetAttribute pChannelSetAttribute
Dim Shared As FnChannelIsActive pChannelIsActive
Dim Shared As FnStreamFree pStreamFree

Dim Shared As Long audioOk
Dim Shared As String audioStatus
Dim Shared As ULong sndHandle(0 To SND_COUNT - 1)
Dim Shared As String sndData(0 To SND_COUNT - 1)   ' WAV bytes must stay alive while loaded
Dim Shared As String musicData
Dim Shared As ULong musicStream
Dim Shared As Long sOn = 1, sVol = 70, mOn = 0, mVol = 35
Dim Shared As String musicFiles(Any)
Dim Shared As Long musicFileN, musicFileIdx
Dim Shared As String gDataDirA, gResDirA

Function Audio_MakeWav(samples() As Short, ByVal n As Long, ByVal rate As Long) As String
    Dim As Long dataBytes = n * 2
    Dim As String h = "RIFF" & MKL(36 + dataBytes) & "WAVE" & "fmt " & MKL(16) & MKShort(1) & MKShort(1) & MKL(rate) & MKL(rate * 2) & MKShort(2) & MKShort(16) & "data" & MKL(dataBytes)
    Dim As String body = Space(dataBytes)
    For i As Long = 0 To n - 1
        Dim As Long v = samples(i)
        body[i * 2] = v And 255
        body[i * 2 + 1] = (v Shr 8) And 255
    Next
    Return h & body
End Function

Const RATE = 22050
Const TWO_PI = 6.28318530718

Private Sub AddTone(buf() As Single, ByVal t0 As Single, ByVal dur As Single, ByVal freq As Single, ByVal amp As Single, ByVal decay As Single, ByVal harm As Single = 0.3)
    Dim As Long s0 = CLng(t0 * RATE), n = CLng(dur * RATE)
    For i As Long = 0 To n - 1
        Dim As Long k = s0 + i
        If k > UBound(buf) Then Exit For
        Dim As Single t = i / RATE
        Dim As Single env = Exp(-t * decay)
        If i < 40 Then env *= i / 40.0          ' click-free attack
        Dim As Single v = Sin(TWO_PI * freq * t) + harm * Sin(TWO_PI * freq * 2 * t) + harm * 0.4 * Sin(TWO_PI * freq * 3 * t)
        buf(k) += v * amp * env
    Next
End Sub

Private Sub AddNoise(buf() As Single, ByVal t0 As Single, ByVal dur As Single, ByVal amp As Single, ByVal decay As Single, ByRef seed As ULong)
    Dim As Long s0 = CLng(t0 * RATE), n = CLng(dur * RATE)
    Dim As Single lp = 0
    For i As Long = 0 To n - 1
        Dim As Long k = s0 + i
        If k > UBound(buf) Then Exit For
        seed = seed * 1664525 + 1013904223
        Dim As Single r = ((seed Shr 8) And &hFFFF) / 32768.0 - 1
        lp += (r - lp) * 0.35                  ' soften
        buf(k) += lp * amp * Exp(-(i / RATE) * decay)
    Next
End Sub

Private Function Render(buf() As Single) As String
    Dim As Long n = UBound(buf) + 1
    Dim As Short s(0 To n - 1)
    Dim As Single mx = 0.0001
    For i As Long = 0 To n - 1
        If Abs(buf(i)) > mx Then mx = Abs(buf(i))
    Next
    Dim As Single g = IIf(mx > 1, 1 / mx, 1)
    For i As Long = 0 To n - 1
        s(i) = CShort(buf(i) * g * 30000)
    Next
    Return Audio_MakeWav(s(), n, RATE)
End Function

Private Function MakeSound(ByVal id As Long) As String
    Dim As ULong seed = 12345 + id * 777
    Dim As Single buf(Any)
    Select Case id
    Case SND_MOVE
        ReDim buf(0 To CLng(0.09 * RATE))
        AddNoise(buf(), 0, 0.05, 0.55, 90, seed)
        AddTone(buf(), 0, 0.09, 190, 0.5, 55, 0.2)
    Case SND_CAPTURE
        ReDim buf(0 To CLng(0.14 * RATE))
        AddNoise(buf(), 0, 0.08, 0.7, 50, seed)
        AddTone(buf(), 0, 0.14, 120, 0.65, 30, 0.3)
        AddTone(buf(), 0.012, 0.1, 240, 0.2, 60, 0.1)
    Case SND_CASTLE
        ReDim buf(0 To CLng(0.2 * RATE))
        AddNoise(buf(), 0, 0.05, 0.5, 90, seed)
        AddTone(buf(), 0, 0.09, 190, 0.45, 55, 0.2)
        AddNoise(buf(), 0.09, 0.05, 0.5, 90, seed)
        AddTone(buf(), 0.09, 0.09, 170, 0.45, 55, 0.2)
    Case SND_CHECK
        ReDim buf(0 To CLng(0.4 * RATE))
        AddTone(buf(), 0, 0.35, 659, 0.35, 9, 0.25)
        AddTone(buf(), 0.11, 0.3, 880, 0.3, 10, 0.25)
    Case SND_GAMEEND
        ReDim buf(0 To CLng(1.4 * RATE))
        AddTone(buf(), 0, 1.2, 392, 0.3, 3, 0.35)
        AddTone(buf(), 0.15, 1.1, 494, 0.27, 3, 0.35)
        AddTone(buf(), 0.3, 1.0, 587, 0.27, 3, 0.35)
        AddTone(buf(), 0.45, 0.9, 784, 0.22, 3.5, 0.3)
    Case SND_ILLEGAL
        ReDim buf(0 To CLng(0.16 * RATE))
        AddTone(buf(), 0, 0.15, 196, 0.35, 22, 0.5)
        AddTone(buf(), 0, 0.15, 207, 0.25, 22, 0.4)
    Case SND_SUCCESS
        ReDim buf(0 To CLng(0.5 * RATE))
        AddTone(buf(), 0, 0.3, 523, 0.32, 9, 0.3)
        AddTone(buf(), 0.12, 0.35, 784, 0.32, 8, 0.3)
    Case SND_MISTAKE
        ReDim buf(0 To CLng(0.45 * RATE))
        AddTone(buf(), 0, 0.25, 392, 0.3, 10, 0.3)
        AddTone(buf(), 0.13, 0.3, 330, 0.3, 9, 0.3)
    Case SND_CLICK
        ReDim buf(0 To CLng(0.03 * RATE))
        AddNoise(buf(), 0, 0.03, 0.25, 200, seed)
    Case SND_PROMOTE
        ReDim buf(0 To CLng(0.5 * RATE))
        AddTone(buf(), 0, 0.3, 523, 0.3, 9, 0.3)
        AddTone(buf(), 0.09, 0.3, 659, 0.3, 9, 0.3)
        AddTone(buf(), 0.18, 0.35, 784, 0.3, 8, 0.3)
    Case Else
        ReDim buf(0 To 100)
    End Select
    Return Render(buf())
End Function

' A quiet original music-box style loop (procedural): slow chord arpeggios.
Private Function MakeMusic() As String
    Const BEAT = 0.5          ' 120 per minute, eighth-ish feel
    Dim As Single chords(0 To 7, 0 To 3) = { _
        {261.63, 329.63, 392.00, 523.25}, {220.00, 261.63, 329.63, 440.00}, _
        {174.61, 220.00, 261.63, 349.23}, {196.00, 246.94, 293.66, 392.00}, _
        {261.63, 329.63, 392.00, 523.25}, {164.81, 196.00, 246.94, 329.63}, _
        {174.61, 220.00, 261.63, 349.23}, {196.00, 246.94, 293.66, 392.00}}
    Dim As Single total = 8 * 8 * BEAT
    Dim As Single buf(0 To CLng(total * RATE) + RATE)
    Dim As Long pattern(0 To 7) = {0, 1, 2, 3, 2, 1, 2, 1}
    For c As Long = 0 To 7
        For b As Long = 0 To 7
            Dim As Single t = (c * 8 + b) * BEAT
            Dim As Single f = chords(c, pattern(b))
            AddTone(buf(), t, 2.2, f, 0.16, 2.2, 0.18)
            If b = 0 Then AddTone(buf(), t, 3.5, chords(c, 0) / 2, 0.12, 1.2, 0.1)
        Next
    Next
    ' fold the tail of the last notes back to the start so the loop is seamless
    Dim As Long L = CLng(total * RATE)
    For i As Long = L To UBound(buf)
        buf(i - L) += buf(i)
    Next
    ReDim Preserve buf(0 To L - 1)
    Return Render(buf())
End Function

Private Function Sym(ByRef nm As String) As Any Ptr
    Return DyLibSymbol(bassLib, nm)
End Function

Function Audio_Init(ByRef resDir As String, ByRef dataDir As String) As Boolean
    gResDirA = resDir: gDataDirA = dataDir
    audioOk = 0
    If Environ("CHESSTEACHER_NOSOUND") <> "" Then audioStatus = "audio.status.disabled": Return False
    Dim As String override = Environ("CHESSTEACHER_BASS")
#ifdef __FB_WIN32__
    Dim As String cands(0 To 3) = {override, resDir & "\bass.dll", resDir & "\lib\win32\bass.dll", "bass.dll"}
#else
    Dim As String cands(0 To 3) = {override, resDir & "/lib/libbass.so", resDir & "/lib/linux64/libbass.so", resDir & "/libbass.so"}
#endif
    For i As Long = 0 To 3
        If cands(i) <> "" AndAlso (i = 3 OrElse File_Exists(cands(i))) Then
            bassLib = DyLibLoad(cands(i))
            If bassLib Then Exit For
        End If
        If i = 0 AndAlso override <> "" Then Exit For   ' an explicit override that fails means "no BASS"
    Next
    If bassLib = 0 Then audioStatus = "audio.status.nolib": Return False
    pInit = Sym("BASS_Init"): pFree = Sym("BASS_Free")
    pSampleLoad = Sym("BASS_SampleLoad"): pSampleGetChannel = Sym("BASS_SampleGetChannel")
    pStreamCreateFile = Sym("BASS_StreamCreateFile"): pChannelPlay = Sym("BASS_ChannelPlay")
    pChannelStop = Sym("BASS_ChannelStop"): pChannelSetAttribute = Sym("BASS_ChannelSetAttribute")
    pChannelIsActive = Sym("BASS_ChannelIsActive"): pStreamFree = Sym("BASS_StreamFree")
    If pInit = 0 OrElse pSampleLoad = 0 OrElse pSampleGetChannel = 0 OrElse pChannelPlay = 0 OrElse pChannelSetAttribute = 0 OrElse pStreamCreateFile = 0 Then
        DyLibFree(bassLib): bassLib = 0
        audioStatus = "audio.status.nolib"
        Return False
    End If
    If pInit(-1, 44100, 0, 0, 0) = 0 Then
        DyLibFree(bassLib): bassLib = 0
        audioStatus = "audio.status.nodevice"
        Return False
    End If
    For i As Long = 0 To SND_COUNT - 1
        sndData(i) = MakeSound(i)
        sndHandle(i) = pSampleLoad(1, StrPtr(sndData(i)), 0, Len(sndData(i)), 4, BASS_SAMPLE_OVER_POS)
    Next
    ' user music: <data>/music or <resources>/music (*.ogg, *.mp3, *.wav)
    musicFileN = 0
    Dim As String dirs(0 To 1) = {Path_Join(dataDir, "music"), Path_Join(resDir, "music")}
    Dim As String pats(0 To 2) = {"*.ogg", "*.mp3", "*.wav"}
    For d As Long = 0 To 1
        For q As Long = 0 To 2
            Dim As String nm()
            Dim As Long n = Dir_List(dirs(d), pats(q), nm())
            For k As Long = 0 To n - 1
                ReDim Preserve musicFiles(0 To musicFileN)
                musicFiles(musicFileN) = Path_Join(dirs(d), nm(k))
                musicFileN += 1
            Next
        Next
    Next
    audioOk = 1
    audioStatus = "audio.status.ok"
    Return True
End Function

Sub Audio_Shutdown()
    If audioOk Then pFree()
    audioOk = 0
    If bassLib Then DyLibFree(bassLib): bassLib = 0
End Sub

Function Audio_Available() As Boolean
    Return audioOk <> 0
End Function

Function Audio_StatusKey() As String
    If audioStatus = "" Then Return "audio.status.off"
    Return audioStatus
End Function

Sub Audio_Play(ByVal id As Long)
    If audioOk = 0 OrElse sOn = 0 OrElse sVol <= 0 OrElse id < 0 OrElse id >= SND_COUNT Then Exit Sub
    If sndHandle(id) = 0 Then Exit Sub
    Dim As ULong ch = pSampleGetChannel(sndHandle(id), 0)
    If ch = 0 Then Exit Sub
    pChannelSetAttribute(ch, BASS_ATTRIB_VOL, sVol / 100.0 * 0.8)
    pChannelPlay(ch, 0)
End Sub

Private Sub StartMusic()
    If musicStream <> 0 Then Exit Sub
    If musicFileN > 0 Then
        musicFileIdx = musicFileIdx Mod musicFileN
        Dim As String fname = musicFiles(musicFileIdx)
        musicStream = pStreamCreateFile(0, StrPtr(fname), 0, 0, IIf(musicFileN = 1, BASS_SAMPLE_LOOP, 0))
    End If
    If musicStream = 0 Then
        If musicData = "" Then musicData = MakeMusic()
        musicStream = pStreamCreateFile(1, StrPtr(musicData), 0, Len(musicData), BASS_SAMPLE_LOOP)
    End If
    If musicStream Then
        pChannelSetAttribute(musicStream, BASS_ATTRIB_VOL, mVol / 100.0 * 0.5)
        pChannelPlay(musicStream, 0)
    End If
End Sub

Private Sub StopMusic()
    If musicStream = 0 Then Exit Sub
    If pChannelStop Then pChannelStop(musicStream)
    If pStreamFree Then pStreamFree(musicStream)
    musicStream = 0
End Sub

Sub Audio_Apply(ByVal soundOn As Long, ByVal soundVol As Long, ByVal musicOn As Long, ByVal musicVol As Long)
    sOn = soundOn: sVol = soundVol: mOn = musicOn: mVol = musicVol
    If audioOk = 0 Then Exit Sub
    If mOn AndAlso mVol > 0 Then
        StartMusic()
        If musicStream Then pChannelSetAttribute(musicStream, BASS_ATTRIB_VOL, mVol / 100.0 * 0.5)
    Else
        StopMusic()
    End If
End Sub

' Advances a playlist of user music files when one ends.
Sub Audio_Update()
    If audioOk = 0 OrElse musicStream = 0 OrElse musicFileN < 2 OrElse pChannelIsActive = 0 Then Exit Sub
    If pChannelIsActive(musicStream) = 0 Then
        StopMusic()
        musicFileIdx += 1
        StartMusic()
    End If
End Sub
