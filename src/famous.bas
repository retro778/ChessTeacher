' famous.bas - famous games loader and validator
#include once "famous.bi"
#include once "pgn.bi"
#include once "storage.bi"
#include once "i18n.bi"

Dim Shared As FamousGame fg(Any)
Dim Shared As Long fgN

Function Famous_Count() As Long
    Return fgN
End Function

Function Famous_Get(ByVal i As Long) As FamousGame Ptr
    If i < 0 OrElse i >= fgN Then Return 0
    Return @fg(i)
End Function

Function Famous_Find(ByRef id As String) As Long
    For i As Long = 0 To fgN - 1
        If fg(i).id = id Then Return i
    Next
    Return -1
End Function

' text in the wanted language, English if missing
Function Famous_Text(t() As String, ByVal idx As Long, ByVal lang As Long) As String
    If idx < 0 OrElse idx * 2 + 1 > UBound(t) Then Return ""
    If t(idx * 2 + lang) <> "" Then Return t(idx * 2 + lang)
    Return t(idx * 2)
End Function

Private Function FindOrAdd(lbls() As String, txt() As String, ByRef n As Long, ByRef lbl As String) As Long
    For k As Long = 0 To n - 1
        If lbls(k) = lbl Then Return k
    Next
    If n > UBound(lbls) Then ReDim Preserve lbls(0 To n + 16): ReDim Preserve txt(0 To (n + 17) * 2)
    lbls(n) = lbl
    n += 1
    Return n - 1
End Function

Private Sub SetLang(t() As String, ByVal k As Long, ByRef suffix As String, ByRef v As String)
    If k * 2 + 1 > UBound(t) Then ReDim Preserve t(0 To k * 2 + 33)
    If suffix = "en" Then t(k * 2) = v Else t(k * 2 + 1) = v
End Sub

Private Function LoadFile(ByRef path As String, ByRef fname As String, ByRef errMsg As String) As Boolean
    Dim As String c
    If Not File_ReadAll(path, c) Then errMsg = fname & ": cannot read": Return False
    Dim As Long cur = -1
    Dim As Long i = 1
    While i <= Len(c)
        Dim As Long j = InStr(i, c, !"\n")
        If j = 0 Then j = Len(c) + 1
        Dim As String ln = Trim(Mid(c, i, j - i), Any !" \t\r")
        i = j + 1
        If ln = "" OrElse Left(ln, 1) = "#" Then Continue While
        If Left(ln, 5) = "game " Then
            If fgN > UBound(fg) Then ReDim Preserve fg(0 To fgN + 8)
            cur = fgN: fgN += 1
            Dim As FamousGame blank
            fg(cur) = blank
            fg(cur).id = Trim(Mid(ln, 6))
            fg(cur).fileName = fname
            Continue While
        End If
        If cur < 0 Then errMsg = fname & ": data before 'game'": Return False
        Dim As Long eq = InStr(ln, "=")
        If eq = 0 Then errMsg = fname & ": line without '=': " & ln: Return False
        Dim As String k = Trim(Left(ln, eq - 1)), v = Trim(Mid(ln, eq + 1))
        v = Str_Unescape(v)
        With fg(cur)
            Select Case k
            Case "title.en": .title(0) = v
            Case "title.he": .title(1) = v
            Case "white": .white = v
            Case "black": .black = v
            Case "event.en": .event(0) = v
            Case "event.he": .event(1) = v
            Case "date": .date = v
            Case "result": .result = v
            Case "school": .school = v
            Case "opening.en": .opening(0) = v
            Case "opening.he": .opening(1) = v
            Case "source": .source = v
            Case "checked": .checked = v
            Case "srcnote.en": .srcnote(0) = v
            Case "srcnote.he": .srcnote(1) = v
            Case "intro.en": .intro(0) = v
            Case "intro.he": .intro(1) = v
            Case "moves": .moves = v
            Case Else
                ' note.<lbl>.<lang>, guess.<lbl>.<lang>, q.<lbl>.<field>[.<lang>]
                Dim As Long d1 = InStr(k, "."), d2 = InStr(d1 + 1, k, ".")
                If d1 = 0 OrElse d2 = 0 Then errMsg = fname & ": unknown key " & k: Return False
                Dim As String kind = Left(k, d1 - 1), lbl = Mid(k, d1 + 1, d2 - d1 - 1), rest = Mid(k, d2 + 1)
                Select Case kind
                Case "note"
                    Dim As Long q = FindOrAdd(.noteLbl(), .noteTxt(), .noteN, lbl)
                    SetLang(.noteTxt(), q, rest, v)
                Case "guess"
                    Dim As Long q = FindOrAdd(.guessLbl(), .guessHint(), .guessN, lbl)
                    SetLang(.guessHint(), q, rest, v)
                Case "q"
                    Dim As Long q = FindOrAdd(.qLbl(), .qText(), .qN, lbl)
                    If q * 2 + 1 > UBound(.qOpts) Then ReDim Preserve .qOpts(0 To q * 2 + 33): ReDim Preserve .qExplain(0 To q * 2 + 33)
                    If q > UBound(.qAnswer) Then ReDim Preserve .qAnswer(0 To q + 16)
                    Select Case rest
                    Case "text.en", "text.he": SetLang(.qText(), q, Mid(rest, 6), v)
                    Case "opt.en", "opt.he": SetLang(.qOpts(), q, Mid(rest, 5), v)
                    Case "explain.en", "explain.he": SetLang(.qExplain(), q, Mid(rest, 9), v)
                    Case "answer": .qAnswer(q) = ValInt(v)
                    Case Else: errMsg = fname & ": unknown key " & k: Return False
                    End Select
                Case Else
                    errMsg = fname & ": unknown key " & k: Return False
                End Select
            End Select
        End With
    Wend
    Return True
End Function

Function Famous_Load(ByRef dirPath As String, ByRef errMsg As String) As Boolean
    Erase fg
    fgN = 0
    Dim As String nm()
    Dim As Long n = Dir_List(dirPath, "*.txt", nm())
    If n = 0 Then errMsg = "no game files in " & dirPath: Return False
    For k As Long = 0 To n - 1
        If Not LoadFile(Path_Join(dirPath, nm(k)), nm(k), errMsg) Then Return False
    Next
    Return True
End Function

Function Famous_BuildGame(ByVal i As Long, ByRef g As ChGame) As Boolean
    If i < 0 OrElse i >= fgN Then Return False
    Dim As String em
    If Not Pgn_ParseOne(fg(i).moves, g, em) Then Return False
    Game_SetTag(g, "White", fg(i).white)
    Game_SetTag(g, "Black", fg(i).black)
    Game_SetTag(g, "Event", fg(i).event(0))
    Game_SetTag(g, "Date", fg(i).date)
    Game_SetTag(g, "Result", fg(i).result)
    Return True
End Function

' label of the move at node (e.g. "12w"): move number and side of the mover
Function Famous_Label(ByRef g As ChGame, ByVal node As Long) As String
    If node <= 0 Then Return ""
    Dim As ChPos Ptr pp = @g.nodes(g.nodes(node).parent).pos
    Return pp->fullmove & IIf(pp->side = 0, "w", "b")
End Function

Private Function IdxOf(lbls() As String, ByVal n As Long, ByRef lbl As String) As Long
    For k As Long = 0 To n - 1
        If lbls(k) = lbl Then Return k
    Next
    Return -1
End Function

Function Famous_Note(ByVal i As Long, ByRef lbl As String, ByVal lang As Long) As String
    If i < 0 OrElse i >= fgN Then Return ""
    Return Famous_Text(fg(i).noteTxt(), IdxOf(fg(i).noteLbl(), fg(i).noteN, lbl), lang)
End Function

Function Famous_GuessIdx(ByVal i As Long, ByRef lbl As String) As Long
    If i < 0 OrElse i >= fgN Then Return -1
    Return IdxOf(fg(i).guessLbl(), fg(i).guessN, lbl)
End Function

Function Famous_QuestionIdx(ByVal i As Long, ByRef lbl As String) As Long
    If i < 0 OrElse i >= fgN Then Return -1
    Return IdxOf(fg(i).qLbl(), fg(i).qN, lbl)
End Function

Private Sub VErr(errs() As String, ByRef n As Long, ByRef msg As String)
    If n > UBound(errs) Then ReDim Preserve errs(0 To n + 32)
    errs(n) = msg
    n += 1
End Sub

Private Function OptN(ByRef s As String) As Long
    If Trim(s) = "" Then Return 0
    Dim As Long n = 1
    For k As Long = 0 To Len(s) - 1
        If s[k] = Asc("|") Then n += 1
    Next
    Return n
End Function

Private Function BothLang(t() As String, ByVal idx As Long) As Boolean
    If idx * 2 + 1 > UBound(t) Then Return False
    Return t(idx * 2) <> "" AndAlso t(idx * 2 + 1) <> ""
End Function

' Checks every game: legal moves, result, final mate when the score ends with '#', both languages,
' labels that exist in the game, question options and answers.
Function Famous_Validate(errs() As String) As Long
    Dim As Long n = 0
    ReDim errs(0 To 31)
    For i As Long = 0 To fgN - 1
        With fg(i)
            Dim As String w = .fileName & " (" & .id & ")"
            For j As Long = 0 To i - 1
                If fg(j).id = .id Then VErr(errs(), n, w & ": duplicate id")
            Next
            If .title(0) = "" OrElse .title(1) = "" Then VErr(errs(), n, w & ": title in both languages")
            If .intro(0) = "" OrElse .intro(1) = "" Then VErr(errs(), n, w & ": intro in both languages")
            If .event(0) = "" OrElse .event(1) = "" Then VErr(errs(), n, w & ": event in both languages")
            If .opening(0) = "" OrElse .opening(1) = "" Then VErr(errs(), n, w & ": opening in both languages")
            If (.srcnote(0) = "") <> (.srcnote(1) = "") Then VErr(errs(), n, w & ": source note in both languages")
            If .white = "" OrElse .black = "" OrElse .date = "" Then VErr(errs(), n, w & ": players and date required")
            If .source = "" OrElse .checked = "" Then VErr(errs(), n, w & ": source and check date required")
            If .school <> "romantic" AndAlso .school <> "classical" AndAlso .school <> "hypermodern" AndAlso .school <> "modern" Then VErr(errs(), n, w & ": unknown school '" & .school & "'")
            If .result <> "1-0" AndAlso .result <> "0-1" AndAlso .result <> "1/2-1/2" Then VErr(errs(), n, w & ": result")
            Dim As ChGame g
            Dim As String em
            If Not Pgn_ParseOne(.moves, g, em) Then
                VErr(errs(), n, w & ": moves do not parse: " & em)
                Continue For
            End If
            ' every label that the score contains
            Dim As String allLbl = "|"
            Dim As Long nd = 0, plies = 0
            While g.nodes(nd).firstChild >= 0
                nd = g.nodes(nd).firstChild
                plies += 1
                allLbl &= Famous_Label(g, nd) & "|"
            Wend
            If plies < 10 Then VErr(errs(), n, w & ": too few moves (" & plies & ")")
            ' the parser stops at the first illegal move: the whole score must be read
            Dim As Long sanCount = 0
            Dim As String mv = " " & .moves & " "
            Dim As Long a = 1
            While a <= Len(mv)
                Dim As Long b = InStr(a + 1, mv, " ")
                If b = 0 Then Exit While
                Dim As String tok = Mid(mv, a + 1, b - a - 1)
                Dim As Long dot = InStrRev(tok, ".")
                If dot > 0 Then tok = Mid(tok, dot + 1)
                If tok <> "" AndAlso tok <> "1-0" AndAlso tok <> "0-1" AndAlso tok <> "1/2-1/2" AndAlso tok <> "*" Then sanCount += 1
                a = b
            Wend
            If sanCount <> plies Then VErr(errs(), n, w & ": " & sanCount & " moves in the score, " & plies & " legal")
            If g.result <> "" AndAlso g.result <> "*" AndAlso g.result <> .result Then VErr(errs(), n, w & ": result in the score differs")
            Dim As Long st = Pos_Status(g.nodes(nd).pos)
            If InStr(.moves, "#") > 0 AndAlso st <> ST_CHECKMATE Then VErr(errs(), n, w & ": the score ends with # but the final position is not mate")
            If st = ST_CHECKMATE Then
                Dim As String winner = IIf(g.nodes(nd).pos.side = 0, "0-1", "1-0")
                If winner <> .result Then VErr(errs(), n, w & ": mate does not match the result")
            End If
            For k As Long = 0 To .noteN - 1
                If InStr(allLbl, "|" & .noteLbl(k) & "|") = 0 Then VErr(errs(), n, w & ": note for move " & .noteLbl(k) & " that is not in the game")
                If Not BothLang(.noteTxt(), k) Then VErr(errs(), n, w & ": note " & .noteLbl(k) & " in both languages")
            Next
            For k As Long = 0 To .guessN - 1
                If InStr(allLbl, "|" & .guessLbl(k) & "|") = 0 Then VErr(errs(), n, w & ": guess " & .guessLbl(k) & " is not in the game")
                If Not BothLang(.guessHint(), k) Then VErr(errs(), n, w & ": guess hint " & .guessLbl(k) & " in both languages")
            Next
            If .guessN = 0 Then VErr(errs(), n, w & ": at least one guess-the-move point")
            For k As Long = 0 To .qN - 1
                If InStr(allLbl, "|" & .qLbl(k) & "|") = 0 Then VErr(errs(), n, w & ": question " & .qLbl(k) & " is not in the game")
                If Not (BothLang(.qText(), k) AndAlso BothLang(.qOpts(), k) AndAlso BothLang(.qExplain(), k)) Then VErr(errs(), n, w & ": question " & .qLbl(k) & " in both languages")
                Dim As Long o0 = OptN(.qOpts(k * 2)), o1 = OptN(.qOpts(k * 2 + 1))
                If o0 < 2 OrElse o0 <> o1 Then VErr(errs(), n, w & ": question " & .qLbl(k) & " options")
                If .qAnswer(k) < 1 OrElse .qAnswer(k) > o0 Then VErr(errs(), n, w & ": question " & .qLbl(k) & " answer")
            Next
        End With
    Next
    Return n
End Function
