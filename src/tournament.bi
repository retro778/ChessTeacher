' tournament.bi - offline tournaments against computer opponents (GUI-free, docs/TOURNAMENTS.md).
' Round-robin (single or double, Berger tables) and knockout (two-game matches, tiebreak games).
' Games between two computer players are simulated from their nominal training strengths
' (clearly marked); the learner's games are played on the board.
#pragma once

Const TF_RR = 0
Const TF_DRR = 1
Const TF_KO = 2

Const TS_RUNNING = 0
Const TS_FINISHED = 1

' nominal training strengths of the computer levels (program-internal scale, not Elo/FIDE)
Declare Function Level_Strength(ByVal level As Long) As Long

Type OppProfile
    id As String
    nm(0 To 1) As String
    desc(0 To 1) As String
    level As Long
    style As Long
    bookWhite As String
    bookE4 As String
    bookD4 As String
    bookOther As String
End Type

Declare Function Prof_Load(ByRef path As String, ByRef errMsg As String) As Boolean
Declare Function Prof_Count() As Long
Declare Function Prof_Get(ByVal i As Long) As OppProfile Ptr
Declare Function Prof_Find(ByRef id As String) As Long
Declare Function Prof_BookMove(ByRef pr As OppProfile, ByRef movesSoFar As String) As String

Type TPlayer
    profile As String         ' "" = the learner
    strength As Long
End Type

Type TGame
    round As Long             ' 1-based
    white As Long             ' player index
    black As Long
    result As String          ' "" = not played, "1-0", "0-1", "1/2-1/2"
    simulated As Long         ' 1 = computer against computer, result simulated
    match As Long             ' knockout: match number (0-based), -1 otherwise
    file As String            ' archived PGN of a learner game
End Type

Type TMatch                   ' knockout
    stage As Long             ' 1 = first round, ...
    a As Long                 ' player index (or -1 = waiting for a winner)
    b As Long                 ' -1 = bye
    feedA As Long             ' match whose winner becomes a (-1 = none)
    feedB As Long
    winner As Long            ' -1 = undecided
    games As Long             ' games played so far
End Type

Type Tournament
    id As String
    name As String
    format As Long
    status As Long
    created As Long           ' day number
    seed As ULong
    timeBase As Long          ' minutes (0 = no clock)
    timeInc As Long           ' seconds
    nPlayers As Long
    players(0 To 15) As TPlayer
    nGames As Long
    games(0 To 255) As TGame
    nMatches As Long
    matches(0 To 31) As TMatch
    rounds As Long
End Type

Type TStanding
    player As Long
    points As Single
    played As Long
    wins As Long
    sb As Single              ' Sonneborn-Berger
    rank As Long
End Type

Declare Sub Tour_Create(ByRef t As Tournament, ByRef id As String, ByRef nm As String, ByVal format As Long, profiles() As String, ByVal nOpp As Long, ByVal learnerStrength As Long, ByVal seed As ULong)
Declare Function Tour_NextLearnerGame(ByRef t As Tournament) As Long
Declare Sub Tour_SetResult(ByRef t As Tournament, ByVal gi As Long, ByRef result As String, ByRef file As String)
Declare Sub Tour_Advance(ByRef t As Tournament)
Declare Function Tour_CurrentRound(ByRef t As Tournament) As Long
Declare Function Tour_Standings(ByRef t As Tournament, st() As TStanding) As Long
Declare Function Tour_Serialize(ByRef t As Tournament) As String
Declare Function Tour_Parse(ByRef c As String, ByRef t As Tournament) As Boolean
Declare Function Tour_Save(ByRef t As Tournament, ByRef dirPath As String) As Boolean
Declare Function Tour_Load(ByRef path As String, ByRef t As Tournament) As Boolean
Declare Function Tour_SimResult(ByVal sa As Long, ByVal sb As Long, ByRef rng As ULong) As String
Declare Function Tour_LearnerPlace(ByRef t As Tournament) As Long
Declare Function Tour_KOWinner(ByRef t As Tournament) As Long
