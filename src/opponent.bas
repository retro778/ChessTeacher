' opponent.bas - level definitions and move choice
#include once "opponent.bi"

' Levels 1-5 always use the choice method (works with every engine that supports MultiPV).
' Levels 6-9 use the engine's UCI_Elo when available, otherwise a tighter choice method.
' Level 10 is full strength. Strength labels are approximate; see docs/ENGINE.md.
Sub Opp_GetLevel(ByVal level As Long, ByRef e As UciEngine, ByRef lv As OppLevel)
    If level < 1 Then level = 1
    If level > OPP_LEVELS Then level = OPP_LEVELS
    Dim As Long mpv(1 To 9) = {8, 8, 6, 5, 4, 3, 3, 2, 2}
    Dim As Long nds(1 To 9) = {2500, 5000, 10000, 25000, 60000, 150000, 300000, 600000, 1200000}
    Dim As Long loss(1 To 9) = {450, 300, 200, 130, 80, 50, 32, 18, 8}
    Dim As Long temp(1 To 9) = {220, 150, 100, 70, 45, 30, 20, 12, 6}
    Dim As Long elos(6 To 9) = {1320, 1600, 1900, 2300}
    lv.elo = 0: lv.moveMs = 0
    If level = OPP_LEVELS Then
        lv.mode = LVM_FULL
        lv.multiPV = 1
        Exit Sub
    End If
    lv.mode = LVM_CHOICE
    lv.multiPV = mpv(level)
    lv.nodes = nds(level)
    lv.maxLoss = loss(level)
    lv.temperature = temp(level)
    If CBool(level >= 6) AndAlso Eng_HasOption(e, "UCI_LimitStrength") AndAlso Eng_HasOption(e, "UCI_Elo") Then
        Dim As Long want = elos(level)
        Dim As Long mn = Eng_OptionMin(e, "UCI_Elo", want), mx = Eng_OptionMax(e, "UCI_Elo", want)
        If want >= mn AndAlso want <= mx Then
            lv.mode = LVM_ELO
            lv.elo = want
            lv.multiPV = 1
            lv.moveMs = 600
        End If
    End If
    ' an engine without MultiPV can only play its best move at a small budget
    If lv.mode = LVM_CHOICE AndAlso Not Eng_HasOption(e, "MultiPV") Then lv.multiPV = 1
End Sub

Sub Opp_Configure(ByRef e As UciEngine, ByVal level As Long)
    Dim As OppLevel lv
    Opp_GetLevel(level, e, lv)
    If Eng_HasOption(e, "MultiPV") Then Eng_SetOption(e, "MultiPV", Str(lv.multiPV))
    If Eng_HasOption(e, "UCI_LimitStrength") Then
        Eng_SetOption(e, "UCI_LimitStrength", IIf(lv.mode = LVM_ELO, "true", "false"))
        If lv.mode = LVM_ELO Then Eng_SetOption(e, "UCI_Elo", Str(lv.elo))
    End If
    ' "Skill Level" below 20 would weaken the engine a second time: keep it at maximum
    If Eng_HasOption(e, "Skill Level") Then Eng_SetOption(e, "Skill Level", Str(Eng_OptionMax(e, "Skill Level", 20)))
End Sub

Function Opp_StartSearch(ByRef e As UciEngine, ByVal level As Long, ByRef startFen As String, ByRef moves As String, ByVal fullMoveMs As Long) As Boolean
    Dim As OppLevel lv
    Opp_GetLevel(level, e, lv)
    Select Case lv.mode
    Case LVM_CHOICE
        Return Eng_Go(e, startFen, moves, LIM_NODES, lv.nodes)
    Case LVM_ELO
        Return Eng_Go(e, startFen, moves, LIM_MOVETIME, lv.moveMs)
    Case Else
        Return Eng_Go(e, startFen, moves, LIM_MOVETIME, IIf(fullMoveMs > 0, fullMoveMs, 2000))
    End Select
End Function

Private Function LineScore(ByRef ln As EngLine) As Long
    If ln.isMate Then Return IIf(ln.score > 0, 100000 - ln.score * 10, -100000 - ln.score * 10)
    Return ln.score
End Function

Private Function FirstMove(ByRef pv As String) As String
    Dim As Long sp = InStr(pv, " ")
    Return IIf(sp > 0, Left(pv, sp - 1), pv)
End Function

' Bonus in centipawns that a style gives to a candidate move (only used to weight the choice).
Function Opp_StyleBonus(ByRef p As ChPos, ByRef m As ChMove, ByVal style As Long) As Long
    Dim As Long t = PieceType(m.pc), b = 0
    Dim As Long toRank = SqRank(m.dest), fromRank = SqRank(m.from)
    Dim As Long rel = IIf(p.side = CLR_WHITE, toRank, 7 - toRank)
    Select Case style
    Case STYLE_ATTACK
        Dim As ChPos q = p
        Pos_MakeMove(q, m)
        If Pos_InCheck(q) Then b += 40
        If m.cap <> 0 Then b += 25
        If rel >= 4 AndAlso t <> PC_KING Then b += 15
    Case STYLE_SOLID
        If m.flags And MF_CASTLE Then b += 40
        ' pieces that stay protected after the move
        Dim As ChPos q = p
        Pos_MakeMove(q, m)
        If Pos_Attacked(q, m.dest, p.side) Then b += 15
    Case STYLE_SPACE
        Dim As Long f = SqFile(m.dest)
        If t = PC_PAWN AndAlso f >= 2 AndAlso f <= 5 AndAlso (rel = 3 OrElse rel = 4) Then b += 30
        If (t = PC_KNIGHT OrElse t = PC_BISHOP) AndAlso (fromRank = 0 OrElse fromRank = 7) Then b += 20
    End Select
    Return b
End Function

' Chooses the move to play from the finished search. Returns a UCI move (validate before use!).
Function Opp_ChooseMove(ByRef e As UciEngine, ByVal level As Long, ByRef rngState As ULong, ByVal style As Long = 0, ByVal curPos As ChPos Ptr = 0) As String
    Dim As OppLevel lv
    Opp_GetLevel(level, e, lv)
    If lv.mode <> LVM_CHOICE OrElse lv.multiPV <= 1 Then Return e.bestmove
    Dim As Long n = 0, best = -999999
    For i As Long = 1 To ENG_MAXPV
        If e.lines(i).valid Then
            n = i
            If LineScore(e.lines(i)) > best Then best = LineScore(e.lines(i))
        End If
    Next
    If n <= 1 Then Return e.bestmove
    ' a forced mate for us is always taken from level 3 upwards
    If level >= 3 AndAlso e.lines(1).isMate AndAlso e.lines(1).score > 0 Then Return FirstMove(e.lines(1).pv)
    Dim As Double w(1 To ENG_MAXPV), total = 0
    For i As Long = 1 To n
        w(i) = 0
        If e.lines(i).valid AndAlso e.lines(i).pv <> "" Then
            Dim As Long loss = best - LineScore(e.lines(i))
            If loss <= lv.maxLoss Then
                ' the style shifts the preference among acceptable moves only
                Dim As Double tmp = lv.temperature
                Dim As Long bonus = 0
                If style <> STYLE_BALANCED AndAlso curPos <> 0 Then
                    Dim As ChMove cm
                    If Mv_FromUCI(*curPos, FirstMove(e.lines(i).pv), cm) Then bonus = Opp_StyleBonus(*curPos, cm, style)
                    If style = STYLE_SOLID Then tmp = tmp * 0.6
                End If
                w(i) = Exp(-(loss - bonus) / tmp)
                total += w(i)
            End If
        End If
    Next
    If total <= 0 Then Return e.bestmove
    rngState = rngState * 1664525 + 1013904223
    Dim As Double r = ((rngState Shr 8) And &hFFFFFF) / 16777216.0 * total
    For i As Long = 1 To n
        r -= w(i)
        If r <= 0 AndAlso w(i) > 0 Then Return FirstMove(e.lines(i).pv)
    Next
    Return FirstMove(e.lines(1).pv)
End Function

' Evaluation of the last search from the moving side's point of view (centipawns, mate = large).
Function Opp_EvalForMover(ByRef e As UciEngine) As Long
    If e.lines(1).valid = 0 Then Return 0
    Return LineScore(e.lines(1))
End Function

Function Opp_LevelDescKey(ByVal level As Long, ByRef e As UciEngine) As String
    Dim As OppLevel lv
    Opp_GetLevel(level, e, lv)
    Select Case lv.mode
    Case LVM_ELO: Return "opp.desc.elo"
    Case LVM_FULL: Return "opp.desc.full"
    End Select
    Return "opp.desc.level" & level
End Function
