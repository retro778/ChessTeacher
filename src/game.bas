' game.bas - game record, draw rules and clocks
#include once "game.bi"

Private Function NewNode(ByRef g As ChGame) As Long
    If g.count > UBound(g.nodes) Then ReDim Preserve g.nodes(0 To g.count * 2 + 16)
    Dim As Long i = g.count
    g.count += 1
    With g.nodes(i)
        .parent = -1: .firstChild = -1: .nextSibling = -1
        .san = "": .comment = "": .nags = "": .clockMs = -1
    End With
    Return i
End Function

Sub Game_Init(ByRef g As ChGame, ByRef fen As String = "")
    Ch_Init()
    Erase g.nodes
    ReDim g.nodes(0 To 63)
    g.count = 0
    Dim As Long r = NewNode(g)
    Dim As String e
    If fen = "" OrElse Not Pos_FromFEN(g.nodes(r).pos, fen, e) Then Pos_SetStart(g.nodes(r).pos)
    g.nodes(r).key = Pos_RepKey(g.nodes(r).pos)
    g.cur = r
    Erase g.tagN: Erase g.tagV
    g.tagCount = 0
    g.result = "*"
    g.term = TERM_NONE
    g.termSide = -1
    Game_SetTag(g, "Event", "?")
    Game_SetTag(g, "Site", "?")
    Game_SetTag(g, "Date", "????.??.??")
    Game_SetTag(g, "Round", "?")
    Game_SetTag(g, "White", "?")
    Game_SetTag(g, "Black", "?")
    Game_SetTag(g, "Result", "*")
    Dim As String sf = Pos_ToFEN(g.nodes(r).pos)
    If sf <> "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1" Then
        Game_SetTag(g, "SetUp", "1")
        Game_SetTag(g, "FEN", sf)
    End If
End Sub

Sub Game_CopyFrom(ByRef dst As ChGame, ByRef src As ChGame)
    Erase dst.nodes
    ReDim dst.nodes(0 To UBound(src.nodes))
    For i As Long = 0 To src.count - 1
        dst.nodes(i) = src.nodes(i)
    Next
    dst.count = src.count
    dst.cur = src.cur
    Erase dst.tagN: Erase dst.tagV
    dst.tagCount = 0
    For i As Long = 0 To src.tagCount - 1
        Game_SetTag(dst, src.tagN(i), src.tagV(i))
    Next
    dst.result = src.result
    dst.term = src.term
    dst.termSide = src.termSide
End Sub

Function Game_Pos(ByRef g As ChGame) As ChPos Ptr
    Return @g.nodes(g.cur).pos
End Function

Function Game_StartFEN(ByRef g As ChGame) As String
    Return Pos_ToFEN(g.nodes(0).pos)
End Function

Function Game_AddMove(ByRef g As ChGame, ByRef m As ChMove) As Long
    Dim As ChMove lm
    If Not Pos_FindLegal(g.nodes(g.cur).pos, m.from, m.dest, m.promo, lm) Then Return -1
    ' existing continuation?
    Dim As Long c = g.nodes(g.cur).firstChild, last = -1
    While c >= 0
        If Mv_Same(g.nodes(c).mv, lm) Then g.cur = c: Return c
        last = c
        c = g.nodes(c).nextSibling
    Wend
    Dim As Long parent = g.cur
    Dim As Long n = NewNode(g)
    With g.nodes(n)
        .parent = parent
        .mv = lm
        .san = Mv_ToSAN(g.nodes(parent).pos, lm)
        .pos = g.nodes(parent).pos
        Pos_MakeMove(.pos, lm)
        .key = Pos_RepKey(.pos)
    End With
    If last < 0 Then g.nodes(parent).firstChild = n Else g.nodes(last).nextSibling = n
    g.cur = n
    Return n
End Function

' Adds a move and makes it the main continuation of the current node.
Function Game_AddMoveMain(ByRef g As ChGame, ByRef m As ChMove) As Long
    Dim As Long n = Game_AddMove(g, m)
    If n >= 0 Then Game_PromoteVariation(g, n)
    Return n
End Function

Sub Game_TruncateAfter(ByRef g As ChGame, ByVal nodeIdx As Long)
    If nodeIdx < 0 OrElse nodeIdx >= g.count Then Exit Sub
    g.nodes(nodeIdx).firstChild = -1
    ' (unreferenced nodes stay in the array until the game is reloaded)
End Sub

Function Game_Back(ByRef g As ChGame) As Boolean
    If g.nodes(g.cur).parent < 0 Then Return False
    g.cur = g.nodes(g.cur).parent
    Return True
End Function

Function Game_Forward(ByRef g As ChGame) As Boolean
    If g.nodes(g.cur).firstChild < 0 Then Return False
    g.cur = g.nodes(g.cur).firstChild
    Return True
End Function

Sub Game_GoStart(ByRef g As ChGame)
    g.cur = 0
End Sub

Sub Game_GoEnd(ByRef g As ChGame)
    While Game_Forward(g): Wend
End Sub

Sub Game_GoTo(ByRef g As ChGame, ByVal nodeIdx As Long)
    If nodeIdx >= 0 AndAlso nodeIdx < g.count Then g.cur = nodeIdx
End Sub

Function Game_Ply(ByRef g As ChGame, ByVal nodeIdx As Long) As Long
    Dim As Long n = 0
    While nodeIdx > 0
        nodeIdx = g.nodes(nodeIdx).parent
        n += 1
    Wend
    Return n
End Function

Function Game_IsMainline(ByRef g As ChGame, ByVal nodeIdx As Long) As Boolean
    While nodeIdx > 0
        Dim As Long p = g.nodes(nodeIdx).parent
        If g.nodes(p).firstChild <> nodeIdx Then Return False
        nodeIdx = p
    Wend
    Return True
End Function

Function Game_MainlineEnd(ByRef g As ChGame) As Long
    Dim As Long n = 0
    While g.nodes(n).firstChild >= 0
        n = g.nodes(n).firstChild
    Wend
    Return n
End Function

' Number of times the position at nodeIdx occurred on the path from the start.
Function Game_RepCount(ByRef g As ChGame, ByVal nodeIdx As Long) As Long
    Dim As ULongInt k = g.nodes(nodeIdx).key
    Dim As Long n = 0, i = nodeIdx
    While i >= 0
        If g.nodes(i).key = k Then n += 1
        ' a capture or pawn move is irreversible: earlier positions cannot repeat
        If g.nodes(i).pos.halfmove = 0 Then Exit While
        i = g.nodes(i).parent
    Wend
    Return n
End Function

Function Game_CanClaimRep3(ByRef g As ChGame) As Boolean
    If g.term <> TERM_NONE Then Return False
    Return Game_RepCount(g, g.cur) >= 3
End Function

Function Game_CanClaimFifty(ByRef g As ChGame) As Boolean
    If g.term <> TERM_NONE Then Return False
    Return g.nodes(g.cur).pos.halfmove >= 100
End Function

Sub Game_SetResult(ByRef g As ChGame, ByVal term As Long, ByVal loserSide As Long)
    g.term = term
    g.termSide = loserSide
    Select Case term
    Case TERM_NONE
        g.result = "*"
    Case TERM_CHECKMATE, TERM_RESIGN, TERM_TIMEOUT, TERM_ABANDONED
        g.result = IIf(loserSide = CLR_WHITE, "0-1", "1-0")
    Case Else
        g.result = "1/2-1/2"
    End Select
    Game_SetTag(g, "Result", g.result)
End Sub

' Applies the rules that end a game without a claim. Checkmate is checked first,
' so a mating move takes precedence over the 75-move rule (FIDE 9.6.2).
Function Game_CheckAutoEnd(ByRef g As ChGame) As Long
    If g.term <> TERM_NONE Then Return g.term
    Dim As ChPos Ptr p = @g.nodes(g.cur).pos
    Select Case Pos_Status(*p)
    Case ST_CHECKMATE
        Game_SetResult(g, TERM_CHECKMATE, p->side)
    Case ST_STALEMATE
        Game_SetResult(g, TERM_STALEMATE, -1)
    Case ST_DEAD
        Game_SetResult(g, TERM_DEAD, -1)
    Case Else
        If Game_RepCount(g, g.cur) >= 5 Then
            Game_SetResult(g, TERM_REP5, -1)
        ElseIf p->halfmove >= 150 Then
            Game_SetResult(g, TERM_MOVES75, -1)
        End If
    End Select
    Return g.term
End Function

Function Game_ClaimDraw(ByRef g As ChGame) As Boolean
    If Game_CanClaimRep3(g) Then Game_SetResult(g, TERM_REP3, -1): Return True
    If Game_CanClaimFifty(g) Then Game_SetResult(g, TERM_FIFTY, -1): Return True
    Return False
End Function

' FIDE 6.9: a flag fall loses, unless the opponent cannot checkmate by any legal sequence.
Sub Game_Timeout(ByRef g As ChGame, ByVal flaggedSide As Long)
    If g.term <> TERM_NONE Then Exit Sub
    If Pos_CanEverMate(g.nodes(g.cur).pos, 1 - flaggedSide) Then
        Game_SetResult(g, TERM_TIMEOUT, flaggedSide)
    Else
        Game_SetResult(g, TERM_TIMEOUT_DRAW, flaggedSide)
    End If
End Sub

Function Game_IsOver(ByRef g As ChGame) As Boolean
    Return g.term <> TERM_NONE
End Function

Function Game_GetTag(ByRef g As ChGame, ByRef nm As String) As String
    For i As Long = 0 To g.tagCount - 1
        If g.tagN(i) = nm Then Return g.tagV(i)
    Next
    Return ""
End Function

Sub Game_SetTag(ByRef g As ChGame, ByRef nm As String, ByRef v As String)
    For i As Long = 0 To g.tagCount - 1
        If g.tagN(i) = nm Then g.tagV(i) = v: Exit Sub
    Next
    ReDim Preserve g.tagN(0 To g.tagCount)
    ReDim Preserve g.tagV(0 To g.tagCount)
    g.tagN(g.tagCount) = nm
    g.tagV(g.tagCount) = v
    g.tagCount += 1
End Sub

Function Game_PromoteVariation(ByRef g As ChGame, ByVal nodeIdx As Long) As Boolean
    If nodeIdx <= 0 OrElse nodeIdx >= g.count Then Return False
    Dim As Long p = g.nodes(nodeIdx).parent
    If g.nodes(p).firstChild = nodeIdx Then Return False
    ' unlink, then insert as first child
    Dim As Long c = g.nodes(p).firstChild
    While c >= 0 AndAlso g.nodes(c).nextSibling <> nodeIdx
        c = g.nodes(c).nextSibling
    Wend
    If c < 0 Then Return False
    g.nodes(c).nextSibling = g.nodes(nodeIdx).nextSibling
    g.nodes(nodeIdx).nextSibling = g.nodes(p).firstChild
    g.nodes(p).firstChild = nodeIdx
    Return True
End Function

Sub Game_DeleteVariation(ByRef g As ChGame, ByVal nodeIdx As Long)
    If nodeIdx <= 0 OrElse nodeIdx >= g.count Then Exit Sub
    Dim As Long p = g.nodes(nodeIdx).parent
    ' is cur inside the deleted subtree?
    Dim As Long i = g.cur
    While i > 0 AndAlso i <> nodeIdx
        i = g.nodes(i).parent
    Wend
    If i = nodeIdx Then g.cur = p
    If g.nodes(p).firstChild = nodeIdx Then
        g.nodes(p).firstChild = g.nodes(nodeIdx).nextSibling
    Else
        Dim As Long c = g.nodes(p).firstChild
        While c >= 0 AndAlso g.nodes(c).nextSibling <> nodeIdx
            c = g.nodes(c).nextSibling
        Wend
        If c >= 0 Then g.nodes(c).nextSibling = g.nodes(nodeIdx).nextSibling
    End If
End Sub

' UCI moves from the start position to nodeIdx (for "position fen ... moves ...")
Function Game_MainlineUCI(ByRef g As ChGame, ByVal uptoNode As Long) As String
    Dim As Long path(Any)
    Dim As Long n = 0, i = uptoNode
    While i > 0
        ReDim Preserve path(0 To n)
        path(n) = i: n += 1
        i = g.nodes(i).parent
    Wend
    Dim As String s
    For k As Long = n - 1 To 0 Step -1
        If s <> "" Then s &= " "
        s &= Mv_ToUCI(g.nodes(path(k)).mv)
    Next
    Return s
End Function

Function Term_Key(ByVal term As Long) As String
    Select Case term
    Case TERM_CHECKMATE: Return "term.checkmate"
    Case TERM_STALEMATE: Return "term.stalemate"
    Case TERM_RESIGN: Return "term.resign"
    Case TERM_AGREED: Return "term.agreed"
    Case TERM_REP3: Return "term.rep3"
    Case TERM_FIFTY: Return "term.fifty"
    Case TERM_REP5: Return "term.rep5"
    Case TERM_MOVES75: Return "term.moves75"
    Case TERM_DEAD: Return "term.dead"
    Case TERM_TIMEOUT: Return "term.timeout"
    Case TERM_TIMEOUT_DRAW: Return "term.timeoutdraw"
    Case TERM_ABANDONED: Return "term.abandoned"
    End Select
    Return "term.none"
End Function

' ---------------- clock ----------------

Sub Clock_Setup(ByRef c As ChClock, ByVal baseMs As Long, ByVal incMs As Long)
    c.enabled = IIf(baseMs > 0, 1, 0)
    c.baseMs = baseMs
    c.incMs = incMs
    c.remain(0) = baseMs
    c.remain(1) = baseMs
    c.running = -1
    c.flagged = -1
End Sub

Sub Clock_Start(ByRef c As ChClock, ByVal side As Long, ByVal now As Double)
    If c.enabled = 0 OrElse c.flagged >= 0 Then Exit Sub
    c.running = side
    c.lastTick = now
End Sub

Sub Clock_Stop(ByRef c As ChClock, ByVal now As Double)
    Clock_Update(c, now)
    c.running = -1
End Sub

' Returns the side whose flag has fallen, or -1.
Function Clock_Update(ByRef c As ChClock, ByVal now As Double) As Long
    If c.enabled = 0 Then Return -1
    If c.running >= 0 Then
        Dim As LongInt el = CLngInt((now - c.lastTick) * 1000)
        If el > 0 Then
            c.remain(c.running) -= el
            c.lastTick += el / 1000
        End If
        If c.remain(c.running) <= 0 Then
            c.remain(c.running) = 0
            c.flagged = c.running
            c.running = -1
        End If
    End If
    Return c.flagged
End Function

Sub Clock_MoveMade(ByRef c As ChClock, ByVal mover As Long, ByVal now As Double)
    If c.enabled = 0 Then Exit Sub
    If Clock_Update(c, now) >= 0 Then Exit Sub
    c.remain(mover) += c.incMs
    c.running = 1 - mover
    c.lastTick = now
End Sub

Function Clock_Format(ByVal ms As LongInt) As String
    If ms < 0 Then ms = 0
    Dim As LongInt totalS = ms \ 1000
    Dim As LongInt h = totalS \ 3600, m = (totalS \ 60) Mod 60, s = totalS Mod 60
    If h > 0 Then Return h & ":" & Right("0" & m, 2) & ":" & Right("0" & s, 2)
    If ms < 10000 Then Return m & ":" & Right("0" & s, 2) & "." & ((ms \ 100) Mod 10)
    Return m & ":" & Right("0" & s, 2)
End Function
