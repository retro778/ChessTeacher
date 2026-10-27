' pgn.bas - PGN reader and writer (PGN Standard, Steven J. Edwards 1994)
#include once "pgn.bi"

Function Nag_FromSymbol(ByRef s As String) As Long
    Select Case s
    Case "!": Return 1
    Case "?": Return 2
    Case "!!": Return 3
    Case "??": Return 4
    Case "!?": Return 5
    Case "?!": Return 6
    End Select
    Return 0
End Function

Function Nag_ToSymbol(ByVal n As Long) As String
    Select Case n
    Case 1: Return "!"
    Case 2: Return "?"
    Case 3: Return "!!"
    Case 4: Return "??"
    Case 5: Return "!?"
    Case 6: Return "?!"
    End Select
    Return ""
End Function

' Splits a PGN file into one string per game.
Function Pgn_Split(ByRef text As String, chunks() As String) As Long
    Dim As Long n = 0, i = 1, L = Len(text)
    Dim As String curChunk
    Dim As Long seenMoves = 0
    ReDim chunks(0 To 0)
    While i <= L
        Dim As Long j = InStr(i, text, !"\n")
        If j = 0 Then j = L + 1
        Dim As String ln = Mid(text, i, j - i)
        If Right(ln, 1) = !"\r" Then ln = Left(ln, Len(ln) - 1)
        i = j + 1
        Dim As String tl = LTrim(ln)
        If Left(tl, 1) = "[" AndAlso seenMoves Then
            If n > UBound(chunks) Then ReDim Preserve chunks(0 To n + 16)
            chunks(n) = curChunk: n += 1
            curChunk = "": seenMoves = 0
        End If
        If Len(Trim(tl)) > 0 AndAlso Left(tl, 1) <> "[" AndAlso Left(tl, 1) <> "%" Then seenMoves = 1
        curChunk &= ln & !"\n"
    Wend
    If Len(Trim(curChunk, Any !" \r\n\t")) > 0 Then
        If n > UBound(chunks) Then ReDim Preserve chunks(0 To n)
        chunks(n) = curChunk: n += 1
    End If
    Return n
End Function

Private Function IsMoveNumber(ByRef t As String) As Boolean
    ' "12." "12..." or "12"
    Dim As Long i = 0
    While i < Len(t) AndAlso t[i] >= 48 AndAlso t[i] <= 57: i += 1: Wend
    If i = 0 Then Return False
    While i < Len(t) AndAlso t[i] = Asc("."): i += 1: Wend
    Return i = Len(t)
End Function

Function Pgn_ParseOne(ByRef text As String, ByRef g As ChGame, ByRef errMsg As String) As Boolean
    errMsg = ""
    ' --- tags
    Dim As String tn(Any), tv(Any)
    Dim As Long ntags = 0
    Dim As Long i = 0, L = Len(text)
    Dim As String fen = ""
    ' scan tag section
    Do
        While i < L AndAlso (text[i] = 32 OrElse text[i] = 9 OrElse text[i] = 10 OrElse text[i] = 13): i += 1: Wend
        If i >= L OrElse text[i] <> Asc("[") Then Exit Do
        Dim As Long j = i + 1
        While j < L AndAlso text[j] <> 32 AndAlso text[j] <> Asc("""") AndAlso text[j] <> Asc("]"): j += 1: Wend
        Dim As String nm = Mid(text, i + 2, j - i - 1)
        While j < L AndAlso text[j] <> Asc("""") AndAlso text[j] <> Asc("]"): j += 1: Wend
        Dim As String v
        If j < L AndAlso text[j] = Asc("""") Then
            j += 1
            While j < L AndAlso text[j] <> Asc("""")
                If text[j] = Asc("\") AndAlso j + 1 < L Then j += 1
                v &= Chr(text[j])
                j += 1
            Wend
            j += 1
        End If
        While j < L AndAlso text[j] <> Asc("]") AndAlso text[j] <> 10: j += 1: Wend
        i = j + 1
        ReDim Preserve tn(0 To ntags): ReDim Preserve tv(0 To ntags)
        tn(ntags) = nm: tv(ntags) = v: ntags += 1
        If nm = "FEN" Then fen = v
    Loop
    If fen <> "" Then
        Dim As ChPos tp
        Dim As String ek
        If Not Pos_FromFEN(tp, fen, ek) Then errMsg = "Invalid FEN tag (" & ek & ")": Return False
    End If
    Game_Init(g, fen)
    For k As Long = 0 To ntags - 1
        Game_SetTag(g, tn(k), tv(k))
    Next
    ' --- movetext
    Dim As Long stack(Any)
    Dim As Long sp = 0
    Dim As Long lastNode = 0   ' node of the most recent move at this level
    Dim As String resultTok = ""
    While i < L
        Dim As Long c = text[i]
        If c = 32 OrElse c = 9 OrElse c = 10 OrElse c = 13 Then
            i += 1
        ElseIf c = Asc("{") Then
            Dim As Long j = i + 1
            While j < L AndAlso text[j] <> Asc("}"): j += 1: Wend
            Dim As String cm = Trim(Mid(text, i + 2, j - i - 1), Any !" \r\n\t")
            ' normalise line breaks inside comments
            Dim As String cm2
            For k As Long = 0 To Len(cm) - 1
                If cm[k] = 10 OrElse cm[k] = 13 Then
                    If Right(cm2, 1) <> " " Then cm2 &= " "
                Else
                    cm2 &= Chr(cm[k])
                End If
            Next
            If g.nodes(g.cur).comment <> "" Then g.nodes(g.cur).comment &= " "
            g.nodes(g.cur).comment &= cm2
            i = j + 1
        ElseIf c = Asc(";") Then
            Dim As Long j = i + 1
            While j < L AndAlso text[j] <> 10: j += 1: Wend
            Dim As String cm = Trim(Mid(text, i + 2, j - i - 1), Any !" \r\t")
            If g.nodes(g.cur).comment <> "" Then g.nodes(g.cur).comment &= " "
            g.nodes(g.cur).comment &= cm
            i = j + 1
        ElseIf c = Asc("(") Then
            If lastNode <= 0 Then errMsg = "Variation without a preceding move": Return False
            ReDim Preserve stack(0 To sp)
            stack(sp) = lastNode: sp += 1
            g.cur = g.nodes(lastNode).parent
            lastNode = -1
            i += 1
        ElseIf c = Asc(")") Then
            If sp = 0 Then errMsg = "Unbalanced ')'": Return False
            sp -= 1
            lastNode = stack(sp)
            g.cur = lastNode
            i += 1
        ElseIf c = Asc("$") Then
            Dim As Long j = i + 1
            While j < L AndAlso text[j] >= 48 AndAlso text[j] <= 57: j += 1: Wend
            If g.cur > 0 Then
                If g.nodes(g.cur).nags <> "" Then g.nodes(g.cur).nags &= " "
                g.nodes(g.cur).nags &= Mid(text, i + 1, j - i)
            End If
            i = j
        Else
            Dim As Long j = i
            While j < L AndAlso InStr(!" \t\r\n{}();", Chr(text[j])) = 0: j += 1: Wend
            Dim As String tok = Mid(text, i + 1, j - i)
            i = j
            If tok = "1-0" OrElse tok = "0-1" OrElse tok = "1/2-1/2" OrElse tok = "*" Then
                If sp = 0 Then resultTok = tok
                Continue While
            End If
            ' move number possibly glued to the move: "12.e4" / "12...Nf6"
            Dim As Long k = 0
            While k < Len(tok) AndAlso tok[k] >= 48 AndAlso tok[k] <= 57: k += 1: Wend
            If k > 0 AndAlso k < Len(tok) AndAlso tok[k] = Asc(".") Then
                While k < Len(tok) AndAlso tok[k] = Asc("."): k += 1: Wend
                tok = Mid(tok, k + 1)
            End If
            If tok = "" OrElse IsMoveNumber(tok) Then Continue While
            ' trailing annotation symbols
            Dim As String suffix
            While Len(tok) > 0 AndAlso (Right(tok, 1) = "!" OrElse Right(tok, 1) = "?")
                suffix = Right(tok, 1) & suffix
                tok = Left(tok, Len(tok) - 1)
            Wend
            If tok = "" Then
                ' standalone "!" etc.
                Dim As Long nn = Nag_FromSymbol(suffix)
                If nn > 0 AndAlso g.cur > 0 Then
                    If g.nodes(g.cur).nags <> "" Then g.nodes(g.cur).nags &= " "
                    g.nodes(g.cur).nags &= "$" & nn
                End If
                Continue While
            End If
            If tok = "--" OrElse tok = "Z0" Then errMsg = "Null moves are not supported": Return False
            Dim As ChMove m
            If Not Mv_FromSAN(g.nodes(g.cur).pos, tok, m) Then
                errMsg = "Illegal or ambiguous move '" & tok & "' after " & Pos_ToFEN(g.nodes(g.cur).pos)
                Return False
            End If
            Dim As Long nd = Game_AddMove(g, m)
            If nd < 0 Then errMsg = "Illegal move '" & tok & "'": Return False
            lastNode = nd
            If suffix <> "" Then
                Dim As Long nn = Nag_FromSymbol(suffix)
                If nn > 0 Then g.nodes(nd).nags = "$" & nn
            End If
        End If
    Wend
    If sp <> 0 Then errMsg = "Unclosed variation": Return False
    ' result: from the movetext token, else from the tag
    If resultTok = "" Then resultTok = Game_GetTag(g, "Result")
    If resultTok = "" Then resultTok = "*"
    Game_GoTo(g, Game_MainlineEnd(g))
    ' termination: rule-based where the final position shows it, otherwise from the tags
    Dim As Long st = Pos_Status(g.nodes(g.cur).pos)
    Dim As String tt = LCase(Game_GetTag(g, "Termination"))
    If resultTok = "*" Then
        Game_SetResult(g, TERM_NONE, -1)
    ElseIf st = ST_CHECKMATE Then
        Game_SetResult(g, TERM_CHECKMATE, g.nodes(g.cur).pos.side)
    ElseIf st = ST_STALEMATE AndAlso resultTok = "1/2-1/2" Then
        Game_SetResult(g, TERM_STALEMATE, -1)
    ElseIf resultTok = "1/2-1/2" Then
        Game_SetResult(g, IIf(InStr(tt, "time"), TERM_TIMEOUT_DRAW, TERM_AGREED), -1)
    ElseIf resultTok = "1-0" OrElse resultTok = "0-1" Then
        Game_SetResult(g, IIf(InStr(tt, "time"), TERM_TIMEOUT, TERM_RESIGN), IIf(resultTok = "1-0", CLR_BLACK, CLR_WHITE))
    Else
        errMsg = "Invalid result '" & resultTok & "'": Return False
    End If
    Game_GoStart(g)
    Return True
End Function

' ---------------- export ----------------

' Movetext is collected as tokens, then wrapped at 79 columns.
' "(" sticks to the following token and ")" to the preceding one.
Type PgnWriter
    tok(Any) As String
    n As Long
End Type

Private Sub W_Tok(ByRef w As PgnWriter, ByRef t As String)
    If w.n > UBound(w.tok) Then ReDim Preserve w.tok(0 To w.n * 2 + 32)
    w.tok(w.n) = t
    w.n += 1
End Sub

Private Sub W_Comment(ByRef w As PgnWriter, ByRef cm As String)
    Dim As String c = cm
    ' "}" would end the comment early
    Dim As Long q = InStr(c, "}")
    While q > 0
        c = Left(c, q - 1) & ")" & Mid(c, q + 1)
        q = InStr(c, "}")
    Wend
    Dim As String words = "{" & c & "}"
    Dim As Long i = 1
    While i <= Len(words)
        Dim As Long j = InStr(i, words, " ")
        If j = 0 Then j = Len(words) + 1
        Dim As String wd = Mid(words, i, j - i)
        If wd <> "" Then W_Tok(w, wd)
        i = j + 1
    Wend
End Sub

Private Function W_Join(ByRef w As PgnWriter) As String
    Dim As String s
    Dim As Long lineLen = 0, glue = 0
    For i As Long = 0 To w.n - 1
        Dim As String t = w.tok(i)
        If t = ")" Then
            s &= t: lineLen += 1
            Continue For
        End If
        If lineLen > 0 AndAlso glue = 0 Then
            If lineLen + 1 + Len(t) > 79 Then
                s &= !"\n": lineLen = 0
            Else
                s &= " ": lineLen += 1
            End If
        End If
        s &= t: lineLen += Len(t)
        glue = IIf(t = "(", 1, 0)
    Next
    Return s
End Function

Private Sub W_Line(ByRef g As ChGame, ByRef w As PgnWriter, ByVal n As Long, ByVal isVarStart As Boolean)
    Dim As Long needNum = 1
    Dim As Long first = 1
    While n >= 0
        Dim As ChPos Ptr pp = @g.nodes(g.nodes(n).parent).pos
        If pp->side = CLR_WHITE Then
            W_Tok(w, pp->fullmove & "." & g.nodes(n).san)
        ElseIf needNum Then
            W_Tok(w, pp->fullmove & "..." & g.nodes(n).san)
        Else
            W_Tok(w, g.nodes(n).san)
        End If
        needNum = 0
        If g.nodes(n).nags <> "" Then
            Dim As String ng = g.nodes(n).nags & " "
            Dim As Long a = 1
            While a <= Len(ng)
                Dim As Long b = InStr(a, ng, " ")
                Dim As String t1 = Mid(ng, a, b - a)
                If t1 <> "" Then W_Tok(w, t1)
                a = b + 1
            Wend
        End If
        If g.nodes(n).comment <> "" Then W_Comment(w, g.nodes(n).comment): needNum = 1
        ' alternatives to this move (the first move of a variation has its siblings written by the caller)
        If Not (first <> 0 AndAlso isVarStart) Then
            Dim As Long sib = g.nodes(n).nextSibling
            While sib >= 0
                W_Tok(w, "(")
                W_Line(g, w, sib, True)
                W_Tok(w, ")")
                needNum = 1
                sib = g.nodes(sib).nextSibling
            Wend
        End If
        first = 0
        n = g.nodes(n).firstChild
    Wend
End Sub

Function Pgn_Export(ByRef g As ChGame) As String
    Dim As String s
    Dim As String order(0 To 6) = {"Event", "Site", "Date", "Round", "White", "Black", "Result"}
    Game_SetTag(g, "Result", g.result)
    For k As Long = 0 To 6
        Dim As String v = Game_GetTag(g, order(k))
        If v = "" Then v = "?"
        s &= "[" & order(k) & " """ & v & """]" & !"\n"
    Next
    For k As Long = 0 To g.tagCount - 1
        Dim As Long std = 0
        For j As Long = 0 To 6
            If g.tagN(k) = order(j) Then std = 1
        Next
        If std = 0 Then
            Dim As String v
            For q As Long = 0 To Len(g.tagV(k)) - 1
                If g.tagV(k)[q] = Asc("""") OrElse g.tagV(k)[q] = Asc("\") Then v &= "\"
                v &= Chr(g.tagV(k)[q])
            Next
            s &= "[" & g.tagN(k) & " """ & v & """]" & !"\n"
        End If
    Next
    s &= !"\n"
    Dim As PgnWriter w
    If g.nodes(0).comment <> "" Then W_Comment(w, g.nodes(0).comment)
    If g.nodes(0).firstChild >= 0 Then W_Line(g, w, g.nodes(0).firstChild, False)
    W_Tok(w, g.result)
    s &= W_Join(w) & !"\n"
    Return s
End Function
