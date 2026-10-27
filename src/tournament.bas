' tournament.bas - pairings, results, standings, persistence
#include once "tournament.bi"
#include once "opponent.bi"
#include once "storage.bi"
#include once "i18n.bi"

Function Level_Strength(ByVal level As Long) As Long
    If level < 1 Then level = 1
    If level > 10 Then level = 10
    ' 250 points per level: the stronger level is expected to score about 81 % (consistent with the
    ' small measured samples in docs/ENGINE.md). An internal training scale only.
    Return 600 + (level - 1) * 250
End Function

' ---------------- profiles ----------------

Dim Shared As OppProfile prof(Any)
Dim Shared As Long profN

Function Prof_Count() As Long
    Return profN
End Function

Function Prof_Get(ByVal i As Long) As OppProfile Ptr
    If i < 0 OrElse i >= profN Then Return 0
    Return @prof(i)
End Function

Function Prof_Find(ByRef id As String) As Long
    For i As Long = 0 To profN - 1
        If prof(i).id = id Then Return i
    Next
    Return -1
End Function

Function Prof_Load(ByRef path As String, ByRef errMsg As String) As Boolean
    Dim As String c
    Erase prof
    profN = 0
    If Not File_ReadAll(path, c) Then errMsg = "cannot read " & path: Return False
    Dim As Long cur = -1, i = 1
    While i <= Len(c)
        Dim As Long j = InStr(i, c, !"\n")
        If j = 0 Then j = Len(c) + 1
        Dim As String ln = Trim(Mid(c, i, j - i), Any !" \t\r")
        i = j + 1
        If ln = "" OrElse Left(ln, 1) = "#" Then Continue While
        If Left(ln, 8) = "profile " Then
            If profN > UBound(prof) Then ReDim Preserve prof(0 To profN + 16)
            cur = profN: profN += 1
            Dim As OppProfile blank
            prof(cur) = blank
            prof(cur).id = Trim(Mid(ln, 9))
            prof(cur).level = 1
            Continue While
        End If
        Dim As Long eq = InStr(ln, "=")
        If cur < 0 OrElse eq = 0 Then errMsg = "bad line: " & ln: Return False
        Dim As String k = Trim(Left(ln, eq - 1)), v = Trim(Mid(ln, eq + 1))
        With prof(cur)
            Select Case k
            Case "name.en": .nm(0) = v
            Case "name.he": .nm(1) = v
            Case "desc.en": .desc(0) = v
            Case "desc.he": .desc(1) = v
            Case "level": .level = ValInt(v)
            Case "style"
                Select Case v
                Case "attack": .style = STYLE_ATTACK
                Case "solid": .style = STYLE_SOLID
                Case "space": .style = STYLE_SPACE
                Case Else: .style = STYLE_BALANCED
                End Select
            Case "white": .bookWhite = v
            Case "e4": .bookE4 = v
            Case "d4": .bookD4 = v
            Case "other": .bookOther = v
            Case Else: errMsg = "unknown key " & k: Return False
            End Select
        End With
    Wend
    Return profN > 0
End Function

' The profile's favourite first move (UCI) for the game so far, or "" (only the first move of
' each side comes from the profile; the caller checks legality).
Function Prof_BookMove(ByRef pr As OppProfile, ByRef movesSoFar As String) As String
    Dim As String m = Trim(movesSoFar)
    If m = "" Then Return pr.bookWhite
    If InStr(m, " ") > 0 Then Return ""
    Select Case m
    Case "e2e4": Return pr.bookE4
    Case "d2d4": Return pr.bookD4
    End Select
    Return pr.bookOther
End Function

' ---------------- pairings ----------------

Private Sub AddGame(ByRef t As Tournament, ByVal rno As Long, ByVal w As Long, ByVal b As Long, ByVal mt As Long)
    If t.nGames > 255 Then Exit Sub
    With t.games(t.nGames)
        .round = rno: .white = w: .black = b: .result = "": .file = "": .match = mt
        .simulated = IIf(t.players(w).profile <> "" AndAlso t.players(b).profile <> "", 1, 0)
    End With
    t.nGames += 1
End Sub

' Round-robin by the circle method (the pairing scheme behind the Berger tables): player n-1 stays
' fixed, the others rotate. With an odd number of players the fixed seat is a bye.
' Colours: the fixed player alternates; the other boards alternate by board and round, which gives
' every player at most one colour more than the other over a single cycle.
Private Sub PairRoundRobin(ByRef t As Tournament, ByVal cycles As Long)
    Dim As Long n = t.nPlayers
    Dim As Long seats = IIf(n Mod 2 = 1, n + 1, n)
    Dim As Long rounds1 = seats - 1
    For cy As Long = 0 To cycles - 1
        For r As Long = 0 To rounds1 - 1
            For bd As Long = 0 To seats \ 2 - 1
                Dim As Long a, b
                If bd = 0 Then
                    a = seats - 1
                    b = r
                Else
                    a = (r + bd) Mod rounds1
                    b = (r + rounds1 - bd) Mod rounds1
                End If
                ' a bye (the extra seat) is not a game
                If a >= n OrElse b >= n Then Continue For
                Dim As Long w, bl
                If bd = 0 Then
                    If r Mod 2 = 0 Then w = b: bl = a Else w = a: bl = b
                Else
                    If (bd Mod 2) = 1 Then w = a: bl = b Else w = b: bl = a
                End If
                If cy = 1 Then Swap w, bl
                AddGame(t, cy * rounds1 + r + 1, w, bl, -1)
            Next
        Next
    Next
    t.rounds = cycles * rounds1
End Sub

' Knockout bracket: size = next power of two; seeds 1..n by strength (strongest first); seeds are
' placed in the standard order (1 meets the lowest seed), top seeds get the byes.
Private Sub BuildKnockout(ByRef t As Tournament)
    Dim As Long n = t.nPlayers, size = 2
    While size < n: size *= 2: Wend
    ' seed order by strength
    Dim As Long seed(0 To 15)
    For i As Long = 0 To n - 1: seed(i) = i: Next
    For a As Long = 1 To n - 1
        Dim As Long b = a
        While b > 0 AndAlso t.players(seed(b - 1)).strength < t.players(seed(b)).strength
            Swap seed(b - 1), seed(b)
            b -= 1
        Wend
    Next
    ' standard bracket positions: 1 v size, ... built recursively
    Dim As Long pos1(0 To 15), cnt = 1
    pos1(0) = 1
    While cnt < size
        Dim As Long nxt(0 To 15)
        For k As Long = 0 To cnt - 1
            nxt(2 * k) = pos1(k)
            nxt(2 * k + 1) = 2 * cnt + 1 - pos1(k)
        Next
        cnt *= 2
        For k As Long = 0 To cnt - 1: pos1(k) = nxt(k): Next
    Wend
    t.nMatches = 0
    Dim As Long stageFirst = 0, stageCount = size \ 2, stage = 1
    For k As Long = 0 To stageCount - 1
        Dim As Long sa = pos1(2 * k), sb = pos1(2 * k + 1)
        With t.matches(t.nMatches)
            .stage = 1: .feedA = -1: .feedB = -1: .winner = -1: .games = 0
            .a = IIf(sa <= n, seed(sa - 1), -1)
            .b = IIf(sb <= n, seed(sb - 1), -1)
            If .a < 0 Then Swap .a, .b
        End With
        t.nMatches += 1
    Next
    ' later stages are fed by the winners of earlier matches
    While stageCount > 1
        Dim As Long nextFirst = t.nMatches
        For k As Long = 0 To stageCount \ 2 - 1
            With t.matches(t.nMatches)
                .stage = stage + 1: .a = -1: .b = -1: .winner = -1: .games = 0
                .feedA = stageFirst + 2 * k: .feedB = stageFirst + 2 * k + 1
            End With
            t.nMatches += 1
        Next
        stageFirst = nextFirst
        stageCount \= 2
        stage += 1
    Wend
    t.rounds = stage
End Sub

Sub Tour_Create(ByRef t As Tournament, ByRef id As String, ByRef nm As String, ByVal format As Long, profiles() As String, ByVal nOpp As Long, ByVal learnerStrength As Long, ByVal seed As ULong)
    Dim As Tournament blank
    t = blank
    t.id = id: t.name = nm: t.format = format: t.status = TS_RUNNING
    t.seed = IIf(seed = 0, 12345, seed)
    t.nPlayers = 0
    t.players(0).profile = "": t.players(0).strength = learnerStrength
    t.nPlayers = 1
    For k As Long = 0 To nOpp - 1
        If t.nPlayers > 15 Then Exit For
        Dim As Long pi = Prof_Find(profiles(k))
        t.players(t.nPlayers).profile = profiles(k)
        t.players(t.nPlayers).strength = Level_Strength(IIf(pi >= 0, Prof_Get(pi)->level, 1))
        t.nPlayers += 1
    Next
    If format = TF_KO Then
        BuildKnockout(t)
        Tour_Advance(t)
    Else
        PairRoundRobin(t, IIf(format = TF_DRR, 2, 1))
        Tour_Advance(t)
    End If
End Sub

' ---------------- results ----------------

Private Function NextRng(ByRef rng As ULong) As Double
    rng = rng * 1664525 + 1013904223
    Return ((rng Shr 8) And &hFFFFFF) / 16777216.0
End Function

' A simulated game between two computer players: expected score from the strength difference
' (logistic, 400-point scale), a draw share that is larger between equal players.
Function Tour_SimResult(ByVal sa As Long, ByVal sb As Long, ByRef rng As ULong) As String
    Dim As Double e = 1 / (1 + 10 ^ ((sb - sa) / 400.0))
    Dim As Double pd = 0.30 * (1 - Abs(e - 0.5) * 2)
    Dim As Double pw = e - pd / 2
    If pw < 0 Then pw = 0
    Dim As Double r = NextRng(rng)
    If r < pw Then Return "1-0"
    If r < pw + pd Then Return "1/2-1/2"
    Return "0-1"
End Function

Function Tour_CurrentRound(ByRef t As Tournament) As Long
    For i As Long = 0 To t.nGames - 1
        If t.games(i).result = "" Then Return t.games(i).round
    Next
    Return t.rounds + 1
End Function

' the learner's next unplayed game in the current round, -1 if none
Function Tour_NextLearnerGame(ByRef t As Tournament) As Long
    If t.status = TS_FINISHED Then Return -1
    Dim As Long r = Tour_CurrentRound(t)
    For i As Long = 0 To t.nGames - 1
        With t.games(i)
            If .result = "" AndAlso .round = r AndAlso (.white = 0 OrElse .black = 0) Then Return i
        End With
    Next
    Return -1
End Function

Private Function ScoreOf(ByRef res As String, ByVal asWhite As Long) As Single
    Select Case res
    Case "1-0": Return IIf(asWhite, 1, 0)
    Case "0-1": Return IIf(asWhite, 0, 1)
    Case "1/2-1/2": Return 0.5
    End Select
    Return 0
End Function

' knockout: is the match decided? two games, then single tiebreak games (up to 4 more);
' still level after that: the higher seed (stronger player) goes through
Private Sub KO_Update(ByRef t As Tournament, ByVal mi As Long)
    With t.matches(mi)
        If .winner >= 0 OrElse .a < 0 Then Exit Sub
        If .b < 0 Then .winner = .a: Exit Sub
        Dim As Single sa = 0, sb = 0
        Dim As Long played = 0, pending = 0
        For g As Long = 0 To t.nGames - 1
            If t.games(g).match <> mi Then Continue For
            If t.games(g).result = "" Then pending += 1: Continue For
            played += 1
            sa += ScoreOf(t.games(g).result, IIf(t.games(g).white = .a, 1, 0))
            sb += ScoreOf(t.games(g).result, IIf(t.games(g).white = .b, 1, 0))
        Next
        .games = played
        If pending > 0 Then Exit Sub
        If played >= 2 AndAlso sa <> sb Then
            .winner = IIf(sa > sb, .a, .b)
        ElseIf played >= 6 Then
            .winner = IIf(t.players(.a).strength >= t.players(.b).strength, .a, .b)
        Else
            ' next game: colours alternate, the first game has a with White
            Dim As Long w = IIf(played Mod 2 = 0, .a, .b), bl = IIf(played Mod 2 = 0, .b, .a)
            AddGame(t, .stage, w, bl, mi)
        End If
    End With
End Sub

' simulates computer games of the current round, creates knockout games and detects the end
Sub Tour_Advance(ByRef t As Tournament)
    Dim As Long guard = 0
    Do
        guard += 1
        If guard > 500 Then Exit Do
        Dim As Long changed = 0
        If t.format = TF_KO Then
            For mi As Long = 0 To t.nMatches - 1
                With t.matches(mi)
                    If .a < 0 AndAlso .feedA >= 0 AndAlso t.matches(.feedA).winner >= 0 AndAlso t.matches(.feedB).winner >= 0 Then
                        .a = t.matches(.feedA).winner: .b = t.matches(.feedB).winner
                        changed = 1
                    End If
                    Dim As Long w0 = .winner
                    KO_Update(t, mi)
                    If .winner <> w0 Then changed = 1
                End With
            Next
        End If
        ' simulate computer games of the current round
        Dim As Long r = Tour_CurrentRound(t)
        For i As Long = 0 To t.nGames - 1
            With t.games(i)
                If .result = "" AndAlso .round = r AndAlso .simulated Then
                    Dim As ULong rng = t.seed Xor CULng(i * 2654435761)
                    .result = Tour_SimResult(t.players(.white).strength, t.players(.black).strength, rng)
                    changed = 1
                End If
            End With
        Next
        If changed = 0 Then Exit Do
    Loop
    ' finished?
    Dim As Long open1 = 0
    For i As Long = 0 To t.nGames - 1
        If t.games(i).result = "" Then open1 = 1: Exit For
    Next
    If open1 = 0 Then
        If t.format <> TF_KO OrElse Tour_KOWinner(t) >= 0 Then t.status = TS_FINISHED
    End If
End Sub

Sub Tour_SetResult(ByRef t As Tournament, ByVal gi As Long, ByRef result As String, ByRef file As String)
    If gi < 0 OrElse gi >= t.nGames Then Exit Sub
    t.games(gi).result = result
    t.games(gi).file = file
    Tour_Advance(t)
End Sub

Function Tour_KOWinner(ByRef t As Tournament) As Long
    If t.format <> TF_KO OrElse t.nMatches = 0 Then Return -1
    Return t.matches(t.nMatches - 1).winner
End Function

' ---------------- standings ----------------

' Order: points, then (round-robin) direct encounter between exactly two tied players,
' Sonneborn-Berger, number of wins, then the starting order. Knockout: the stage reached.
Function Tour_Standings(ByRef t As Tournament, st() As TStanding) As Long
    Dim As Long n = t.nPlayers
    ReDim st(0 To n - 1)
    Dim As Single pts(0 To 15)
    For p As Long = 0 To n - 1
        st(p).player = p
        For g As Long = 0 To t.nGames - 1
            With t.games(g)
                If .result = "" Then Continue For
                If .white = p OrElse .black = p Then
                    Dim As Single s = ScoreOf(.result, IIf(.white = p, 1, 0))
                    st(p).points += s
                    st(p).played += 1
                    If s = 1 Then st(p).wins += 1
                End If
            End With
        Next
        pts(p) = st(p).points
    Next
    ' Sonneborn-Berger: sum of the scores of beaten opponents + half of drawn opponents' scores
    For p As Long = 0 To n - 1
        For g As Long = 0 To t.nGames - 1
            With t.games(g)
                If .result = "" OrElse (.white <> p AndAlso .black <> p) Then Continue For
                Dim As Long o = IIf(.white = p, .black, .white)
                st(p).sb += ScoreOf(.result, IIf(.white = p, 1, 0)) * pts(o)
            End With
        Next
    Next
    ' knockout: furthest stage reached counts first
    Dim As Long reach(0 To 15)
    If t.format = TF_KO Then
        For mi As Long = 0 To t.nMatches - 1
            With t.matches(mi)
                If .a >= 0 AndAlso .stage > reach(.a) Then reach(.a) = .stage
                If .b >= 0 AndAlso .stage > reach(.b) Then reach(.b) = .stage
                If .winner >= 0 AndAlso .stage + 1 > reach(.winner) Then reach(.winner) = .stage + 1
            End With
        Next
    End If
    ' sort (insertion sort with the tie-break chain)
    For a As Long = 1 To n - 1
        Dim As Long b = a
        While b > 0
            Dim As TStanding Ptr x = @st(b - 1), y = @st(b)
            Dim As Long better = 0      ' 1 when y must come before x
            If t.format = TF_KO AndAlso reach(y->player) <> reach(x->player) Then
                better = IIf(reach(y->player) > reach(x->player), 1, 0)
            ElseIf y->points <> x->points Then
                better = IIf(y->points > x->points, 1, 0)
            Else
                ' direct encounter
                Dim As Single hy = 0, hx = 0
                For g As Long = 0 To t.nGames - 1
                    With t.games(g)
                        If .result = "" Then Continue For
                        If (.white = y->player AndAlso .black = x->player) OrElse (.white = x->player AndAlso .black = y->player) Then
                            hy += ScoreOf(.result, IIf(.white = y->player, 1, 0))
                            hx += ScoreOf(.result, IIf(.white = x->player, 1, 0))
                        End If
                    End With
                Next
                If hy <> hx Then
                    better = IIf(hy > hx, 1, 0)
                ElseIf y->sb <> x->sb Then
                    better = IIf(y->sb > x->sb, 1, 0)
                ElseIf y->wins <> x->wins Then
                    better = IIf(y->wins > x->wins, 1, 0)
                Else
                    better = IIf(y->player < x->player, 1, 0)
                End If
            End If
            If better = 0 Then Exit While
            Swap st(b - 1), st(b)
            b -= 1
        Wend
    Next
    For k As Long = 0 To n - 1: st(k).rank = k + 1: Next
    Return n
End Function

Function Tour_LearnerPlace(ByRef t As Tournament) As Long
    Dim As TStanding st()
    Dim As Long n = Tour_Standings(t, st())
    For k As Long = 0 To n - 1
        If st(k).player = 0 Then Return k + 1
    Next
    Return 0
End Function

' ---------------- persistence ----------------

Function Tour_Serialize(ByRef t As Tournament) As String
    Dim As String s = "chess-teacher-tournament 1" & !"\n"
    s &= "id " & t.id & !"\n" & "name " & t.name & !"\n"
    s &= "info " & t.format & " " & t.status & " " & t.created & " " & t.seed & " " & t.timeBase & " " & t.timeInc & " " & t.rounds & !"\n"
    For p As Long = 0 To t.nPlayers - 1
        s &= "player " & t.players(p).strength & " " & IIf(t.players(p).profile = "", "-", t.players(p).profile) & !"\n"
    Next
    For m As Long = 0 To t.nMatches - 1
        With t.matches(m)
            s &= "match " & .stage & " " & .a & " " & .b & " " & .feedA & " " & .feedB & " " & .winner & " " & .games & !"\n"
        End With
    Next
    For g As Long = 0 To t.nGames - 1
        With t.games(g)
            s &= "game " & .round & " " & .white & " " & .black & " " & IIf(.result = "", "-", .result) & " " & .simulated & " " & .match & " " & IIf(.file = "", "-", .file) & !"\n"
        End With
    Next
    Return s
End Function

Function Tour_Parse(ByRef c As String, ByRef t As Tournament) As Boolean
    Dim As Tournament blank
    t = blank
    If Left(c, 24) <> "chess-teacher-tournament" Then Return False
    Dim As Long i = InStr(c, !"\n") + 1
    While i <= Len(c)
        Dim As Long j = InStr(i, c, !"\n")
        If j = 0 Then j = Len(c) + 1
        Dim As String ln = Mid(c, i, j - i)
        i = j + 1
        Dim As Long sp = InStr(ln, " ")
        If sp = 0 Then Continue While
        Dim As String k = Left(ln, sp - 1), rest = Mid(ln, sp + 1)
        If k = "id" Then t.id = rest: Continue While
        If k = "name" Then t.name = rest: Continue While
        Dim As String w(0 To 9)
        Dim As Long n = 0, a = 1
        rest &= " "
        While a <= Len(rest) AndAlso n <= 9
            Dim As Long b = InStr(a, rest, " ")
            If b > a Then w(n) = Mid(rest, a, b - a): n += 1
            a = b + 1
        Wend
        Select Case k
        Case "info"
            t.format = ValInt(w(0)): t.status = ValInt(w(1)): t.created = ValInt(w(2))
            t.seed = CULng(ValULng(w(3))): t.timeBase = ValInt(w(4)): t.timeInc = ValInt(w(5)): t.rounds = ValInt(w(6))
        Case "player"
            If t.nPlayers <= 15 Then
                t.players(t.nPlayers).strength = ValInt(w(0))
                t.players(t.nPlayers).profile = IIf(w(1) = "-", "", w(1))
                t.nPlayers += 1
            End If
        Case "match"
            If t.nMatches <= 31 Then
                With t.matches(t.nMatches)
                    .stage = ValInt(w(0)): .a = ValInt(w(1)): .b = ValInt(w(2)): .feedA = ValInt(w(3))
                    .feedB = ValInt(w(4)): .winner = ValInt(w(5)): .games = ValInt(w(6))
                End With
                t.nMatches += 1
            End If
        Case "game"
            If t.nGames <= 255 Then
                With t.games(t.nGames)
                    .round = ValInt(w(0)): .white = ValInt(w(1)): .black = ValInt(w(2))
                    .result = IIf(w(3) = "-", "", w(3)): .simulated = ValInt(w(4)): .match = ValInt(w(5))
                    .file = IIf(w(6) = "-", "", w(6))
                End With
                t.nGames += 1
            End If
        End Select
    Wend
    Return t.id <> "" AndAlso t.nPlayers >= 2
End Function

Function Tour_Save(ByRef t As Tournament, ByRef dirPath As String) As Boolean
    Return Store_WriteChecked(Path_Join(dirPath, t.id & ".dat"), Tour_Serialize(t))
End Function

Function Tour_Load(ByRef path As String, ByRef t As Tournament) As Boolean
    Dim As String c
    If Store_ReadChecked(path, c) < 0 Then Return False
    Return Tour_Parse(c, t)
End Function
