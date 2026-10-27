' course.bas - course loader, answer checking and validation
#include once "course.bi"
#include once "i18n.bi"
#include once "storage.bi"
#include once "tutor.bi"

Const MAX_MODULES = 40
Const MAX_LESSONS = 400
Const MAX_STEPS = 6000

Dim Shared As CourseModule cMod(0 To MAX_MODULES - 1)
Dim Shared As CourseLesson cLes(0 To MAX_LESSONS - 1)
Dim Shared As CourseStep cStep(0 To MAX_STEPS - 1)
Dim Shared As Long cModN, cLesN, cStepN
Dim Shared As String cLoadErrs
Dim Shared As String cStepFile(0 To MAX_STEPS - 1)

Function Course_ModuleCount() As Long
    Return cModN
End Function

Function Course_Module(ByVal i As Long) As CourseModule Ptr
    If i < 0 OrElse i >= cModN Then Return 0
    Return @cMod(i)
End Function

Function Course_LessonCount() As Long
    Return cLesN
End Function

Function Course_Lesson(ByVal i As Long) As CourseLesson Ptr
    If i < 0 OrElse i >= cLesN Then Return 0
    Return @cLes(i)
End Function

Function Course_FindLesson(ByRef id As String) As Long
    For i As Long = 0 To cLesN - 1
        If cLes(i).id = id Then Return i
    Next
    Return -1
End Function

Function Course_Step(ByVal lessonIdx As Long, ByVal stepNo As Long) As CourseStep Ptr
    If lessonIdx < 0 OrElse lessonIdx >= cLesN Then Return 0
    If stepNo < 0 OrElse stepNo >= cLes(lessonIdx).stepCount Then Return 0
    Return @cStep(cLes(lessonIdx).firstStep + stepNo)
End Function

Function Course_StepText(t() As String, ByVal lang As Long) As String
    If t(lang) <> "" Then Return t(lang)
    Return t(0)
End Function

Private Function LangIdx(ByRef suffix As String) As Long
    If suffix = "he" Then Return 1
    If suffix = "en" Then Return 0
    Return -1
End Function

Private Sub AddErr(ByRef s As String)
    cLoadErrs &= s & !"\n"
End Sub

Private Function ParseFile(ByRef path As String, ByRef fname As String) As Boolean
    Dim As String c
    If Not File_ReadAll(path, c) Then AddErr(fname & ": cannot read"): Return False
    If Left(c, 3) = Chr(&hEF, &hBB, &hBF) Then c = Mid(c, 4)
    Dim As Long curMod = -1, curLes = -1, curStep = -1
    Dim As Long i = 1, lineNo = 0
    While i <= Len(c)
        Dim As Long j = InStr(i, c, !"\n")
        If j = 0 Then j = Len(c) + 1
        Dim As String ln = Mid(c, i, j - i)
        i = j + 1
        lineNo += 1
        If Right(ln, 1) = !"\r" Then ln = Left(ln, Len(ln) - 1)
        Dim As String t = Trim(ln)
        If t = "" OrElse Left(t, 1) = "#" Then Continue While
        Dim As Long eq = InStr(t, "=")
        If eq = 0 Then
            ' block header: module X / lesson X / step kind
            Dim As Long sp = InStr(t, " ")
            Dim As String kw = IIf(sp > 0, Left(t, sp - 1), t)
            Dim As String arg = IIf(sp > 0, Trim(Mid(t, sp + 1)), "")
            Select Case kw
            Case "module"
                If cModN >= MAX_MODULES Then AddErr(fname & ":" & lineNo & ": too many modules"): Return False
                curMod = cModN: cModN += 1
                cMod(curMod).id = arg
                cMod(curMod).firstLesson = cLesN
                curLes = -1: curStep = -1
            Case "lesson", "test"
                If curMod < 0 Then AddErr(fname & ":" & lineNo & ": lesson outside a module"): Continue While
                If cLesN >= MAX_LESSONS Then AddErr(fname & ":" & lineNo & ": too many lessons"): Return False
                curLes = cLesN: cLesN += 1
                cLes(curLes).id = arg
                cLes(curLes).moduleId = cMod(curMod).id
                cLes(curLes).isTest = IIf(kw = "test", 1, 0)
                cLes(curLes).firstStep = cStepN
                cMod(curMod).lessonCount += 1
                curStep = -1
            Case "step"
                If curLes < 0 Then AddErr(fname & ":" & lineNo & ": step outside a lesson"): Continue While
                If cStepN >= MAX_STEPS Then AddErr(fname & ":" & lineNo & ": too many steps"): Return False
                curStep = cStepN: cStepN += 1
                cLes(curLes).stepCount += 1
                cStepFile(curStep) = fname
                With cStep(curStep)
                    .lineNo = lineNo
                    Select Case arg
                    Case "text": .kind = STEP_TEXT
                    Case "square": .kind = STEP_SQUARE
                    Case "move": .kind = STEP_MOVE
                    Case "choice": .kind = STEP_CHOICE
                    Case "play": .kind = STEP_PLAY
                    Case Else: AddErr(fname & ":" & lineNo & ": unknown step type '" & arg & "'")
                    End Select
                    .graded = IIf(cLes(curLes).isTest, 1, 0)
                End With
            Case Else
                AddErr(fname & ":" & lineNo & ": unknown line '" & t & "'")
            End Select
            Continue While
        End If
        Dim As String k = Trim(Left(t, eq - 1))
        Dim As String v = Str_Unescape(Trim(Mid(t, eq + 1)))
        ' language suffix
        Dim As String base1 = k, lsuf = ""
        Dim As Long dp = InStrRev(k, ".")
        If dp > 0 AndAlso LangIdx(Mid(k, dp + 1)) >= 0 Then base1 = Left(k, dp - 1): lsuf = Mid(k, dp + 1)
        Dim As Long L = IIf(lsuf <> "", LangIdx(lsuf), 0)
        If curStep >= 0 Then
            With cStep(curStep)
                Select Case base1
                Case "fen": .fen = v
                Case "marks": .marks = v
                Case "arrows": .arrows = v
                Case "labels": .labels = ValInt(v)
                Case "flip": .flip = ValInt(v)
                Case "expect": .expect = v
                Case "line": .lineMoves = v
                Case "answer": .answer = ValInt(v)
                Case "goal": .goal = v
                Case "moves": .maxMoves = ValInt(v)
                Case "graded": .graded = ValInt(v)
                Case "verify": .verify = IIf(v = "best", 1, IIf(v = "sound", 2, 0))
                Case "covers": .covers = v
                Case "text": .txt(L) = v
                Case "hint": .hint(L) = v
                Case "ok": .okMsg(L) = v
                Case "wrong": .wrongMsg(L) = v
                Case "explain": .explain(L) = v
                Case "opt": .opts(L) = v
                Case Else
                    If Left(base1, 6) = "wrong." Then
                        ' specific feedback for one move: wrong.<uci>.en
                        Dim As String mk = Mid(base1, 7)
                        If InStr(.specKeys, "|" & mk & "|") = 0 Then .specKeys &= IIf(.specKeys = "", "|", "") & mk & "|"
                        Dim As Long n = 0, pp = 1
                        ' index of the key
                        Dim As String keys = .specKeys
                        Dim As Long idx = 0, q = 2
                        While q < Len(keys)
                            Dim As Long e2 = InStr(q, keys, "|")
                            If Mid(keys, q, e2 - q) = mk Then Exit While
                            idx += 1
                            q = e2 + 1
                        Wend
                        If UBound(.specMsg) < idx * 2 + 1 Then ReDim Preserve .specMsg(0 To idx * 2 + 1)
                        .specMsg(idx * 2 + L) = v
                    Else
                        AddErr(cStepFile(curStep) & ":" & lineNo & ": unknown step key '" & k & "'")
                    End If
                End Select
            End With
        ElseIf curLes >= 0 Then
            With cLes(curLes)
                Select Case base1
                Case "title": .title(L) = v
                Case "objective": .objective(L) = v
                Case "requires": .requires = v
                Case "topic": .topic = v
                Case "mistakes": .mistakes = v
                Case Else: AddErr(fname & ":" & lineNo & ": unknown lesson key '" & k & "'")
                End Select
            End With
        ElseIf curMod >= 0 Then
            With cMod(curMod)
                Select Case base1
                Case "title": .title(L) = v
                Case "desc": .desc(L) = v
                Case "requires": .requires = v
                Case Else: AddErr(fname & ":" & lineNo & ": unknown module key '" & k & "'")
                End Select
            End With
        Else
            AddErr(fname & ":" & lineNo & ": value outside a block")
        End If
    Wend
    Return True
End Function

' Loads every *.txt in dirPath (sorted by name) as course data.
Function Course_Load(ByRef dirPath As String, ByRef errMsg As String) As Boolean
    For i As Long = 0 To cStepN - 1
        Erase cStep(i).specMsg
        Dim As CourseStep blank
        cStep(i) = blank
    Next
    For i As Long = 0 To cLesN - 1
        Dim As CourseLesson bl
        cLes(i) = bl
    Next
    For i As Long = 0 To cModN - 1
        Dim As CourseModule bm
        cMod(i) = bm
    Next
    cModN = 0: cLesN = 0: cStepN = 0
    cLoadErrs = ""
    Dim As String names()
    Dim As Long n = Dir_List(dirPath, "*.txt", names())
    If n = 0 Then errMsg = "no course files in " & dirPath: Return False
    For i As Long = 0 To n - 1
        ParseFile(Path_Join(dirPath, names(i)), names(i))
    Next
    errMsg = cLoadErrs
    Return cLoadErrs = ""
End Function

Function Course_SpecificFeedback(ByRef st As CourseStep, ByRef uci As String, ByVal lang As Long) As String
    If st.specKeys = "" Then Return ""
    Dim As Long idx = 0, q = 2
    While q < Len(st.specKeys)
        Dim As Long e2 = InStr(q, st.specKeys, "|")
        If Mid(st.specKeys, q, e2 - q) = uci Then
            If idx * 2 + 1 > UBound(st.specMsg) Then Return ""
            Dim As String v = st.specMsg(idx * 2 + lang)
            If v = "" Then v = st.specMsg(idx * 2)
            Return v
        End If
        idx += 1
        q = e2 + 1
    Wend
    Return ""
End Function

Function Course_LineFirst(ByRef tok As String) As String
    Dim As Long p = InStr(tok, "/")
    If p = 0 Then Return tok
    Return Left(tok, p - 1)
End Function

Function Course_LineTokMatches(ByRef tok As String, ByRef uci As String) As Boolean
    Return InStr("/" & tok & "/", "/" & uci & "/") > 0
End Function

' pieces other than pawns and kings of one side (a promotion raises this number)
Private Function PieceCount(ByRef p As ChPos, ByVal side As Long) As Long
    Dim As Long n = 0
    For s As Long = 0 To 63
        Dim As Long t = PieceType(p.sq(s))
        If p.sq(s) <> 0 AndAlso PieceColor(p.sq(s)) = side AndAlso t >= PC_KNIGHT AndAlso t <= PC_QUEEN Then n += 1
    Next
    Return n
End Function

Private Function PromotedSince(ByRef start As ChPos, ByRef p As ChPos, ByVal side As Long) As Boolean
    ' captures only lower the count, so a higher count means a promotion; also compare queens
    Dim As Long q0 = 0, q1 = 0
    For s As Long = 0 To 63
        If start.sq(s) = MakePiece(side, PC_QUEEN) Then q0 += 1
        If p.sq(s) = MakePiece(side, PC_QUEEN) Then q1 += 1
    Next
    Return PieceCount(p, side) > PieceCount(start, side) OrElse q1 > q0
End Function

Function Course_PlayStatus(ByRef st As CourseStep, ByRef start As ChPos, ByRef p As ChPos, ByVal studentSide As Long, ByVal studentMoves As Long, ByRef reasonKey As String) As Long
    Dim As Long opp = 1 - studentSide
    Dim As Long status = Pos_Status(p)
    reasonKey = ""
    If status = ST_CHECKMATE Then
        If p.side = opp Then
            If st.goal = "mate" OrElse st.goal = "draw" OrElse st.goal = "promote" Then reasonKey = "play.ok.mate": Return 1
        End If
        reasonKey = "play.fail.mated": Return -1
    End If
    Select Case st.goal
    Case "mate"
        If status = ST_STALEMATE Then reasonKey = "play.fail.stalemate": Return -1
        If status = ST_DEAD Then reasonKey = "play.fail.material": Return -1
        If p.side = opp AndAlso st.maxMoves > 0 AndAlso studentMoves >= st.maxMoves Then reasonKey = "play.fail.toolong": Return -1
    Case "promote"
        If PromotedSince(start, p, studentSide) Then reasonKey = "play.ok.promote": Return 1
        If PromotedSince(start, p, opp) Then reasonKey = "play.fail.opppromote": Return -1
        If status <> ST_NORMAL Then reasonKey = "play.fail.draw": Return -1
        Dim As Long pawns = 0
        For s As Long = 0 To 63
            If p.sq(s) = MakePiece(studentSide, PC_PAWN) Then pawns += 1
        Next
        If pawns = 0 Then reasonKey = "play.fail.pawnlost": Return -1
        If p.side = opp AndAlso st.maxMoves > 0 AndAlso studentMoves >= st.maxMoves Then reasonKey = "play.fail.toolong": Return -1
    Case "draw"
        If PromotedSince(start, p, opp) Then reasonKey = "play.fail.opppromote": Return -1
        If status = ST_STALEMATE OrElse status = ST_DEAD Then reasonKey = "play.ok.draw": Return 1
        If p.side = opp AndAlso st.maxMoves > 0 AndAlso studentMoves >= st.maxMoves Then reasonKey = "play.ok.held": Return 1
    End Select
    Return 0
End Function

Function Course_StepPos(ByRef st As CourseStep, ByRef p As ChPos) As Boolean
    Dim As String e
    If st.fen = "" Then Return False
    If st.fen = "start" Then Pos_SetStart(p): Return True
    Return Pos_FromFEN(p, st.fen, e)
End Function

' Does one expectation token match the (legal) move m in position p?
Private Function TokenMatches(ByRef tok As String, ByRef p As ChPos, ByRef m As ChMove) As Boolean
    Dim As String t = Trim(tok)
    If t = "" Then Return False
    Dim As ChPos q = p
    Pos_MakeMove(q, m)
    If t = "any" Then Return True
    If t = "capture" Then Return (m.flags And MF_CAPTURE) <> 0
    If t = "check" Then Return Pos_InCheck(q)
    If t = "mate" Then Return Pos_Status(q) = ST_CHECKMATE
    If t = "castle" Then Return (m.flags And MF_CASTLE) <> 0
    If t = "promote" Then Return m.promo <> 0
    If t = "safe" Then
        ' the moved piece is not left hanging (attacked and not defended enough)
        Dim As Long hs(Any)
        Dim As Long n = Tut_HangingPieces(q, p.side, hs())
        For i As Long = 0 To IIf(n > 16, 16, n) - 1
            If hs(i) = m.dest Then Return False
        Next
        Return True
    End If
    If Left(t, 8) = "promote:" Then
        Dim As String L = LCase(Mid(t, 9, 1))
        Return m.promo <> 0 AndAlso LCase(Piece_Letter(m.promo)) = L
    End If
    If Left(t, 3) = "to:" Then Return m.dest = Sq_Parse(Mid(t, 4))
    If Left(t, 5) = "from:" OrElse Left(t, 6) = "piece:" Then
        Return m.from = Sq_Parse(Mid(t, InStr(t, ":") + 1))
    End If
    Dim As ChMove want
    If Mv_FromUCI(p, t, want) OrElse Mv_FromSAN(p, t, want) Then Return Mv_Same(want, m)
    Return False
End Function

' A token may combine conditions with "+": "to:e4+capture"
Private Function AltMatches(ByRef alt As String, ByRef p As ChPos, ByRef m As ChMove) As Boolean
    Dim As String s = alt & "+"
    Dim As Long a = 1
    Dim As Long any1 = 0
    While a <= Len(s)
        Dim As Long b = InStr(a, s, "+")
        ' "+" can also be the SAN check suffix: only split when the part is a known pattern
        Dim As String part = Mid(s, a, b - a)
        If part <> "" Then
            any1 = 1
            If Not TokenMatches(part, p, m) Then Return False
        End If
        a = b + 1
    Wend
    Return any1 <> 0
End Function

Function Course_MatchMove(ByRef st As CourseStep, ByRef p As ChPos, ByRef m As ChMove) As Boolean
    Dim As String s = st.expect & ","
    Dim As Long a = 1
    While a <= Len(s)
        Dim As Long b = InStr(a, s, ",")
        Dim As String alt = Trim(Mid(s, a, b - a))
        If alt <> "" Then
            If AltMatches(alt, p, m) Then Return True
        End If
        a = b + 1
    Wend
    Return False
End Function

' A move that solves the step (for "show solution" and validation).
Function Course_SolutionMove(ByRef st As CourseStep, ByRef p As ChPos, ByRef m As ChMove) As Boolean
    Dim As ChMoveList ml
    Pos_GenLegal(p, ml)
    ' prefer a concrete move written first in the expectation
    Dim As String first = Trim(st.expect)
    Dim As Long c = InStr(first, ",")
    If c > 0 Then first = Trim(Left(first, c - 1))
    Dim As ChMove want
    If InStr(first, ":") = 0 AndAlso (Mv_FromUCI(p, first, want) OrElse Mv_FromSAN(p, first, want)) Then m = want: Return True
    For i As Long = 0 To ml.count - 1
        If Course_MatchMove(st, p, ml.m(i)) Then m = ml.m(i): Return True
    Next
    Return False
End Function

Function Course_LessonForMistake(ByRef category As String) As Long
    For i As Long = 0 To cLesN - 1
        If InStr(" " & cLes(i).mistakes & " ", " " & category & " ") > 0 Then Return i
    Next
    Return -1
End Function

' ---------------- validation ----------------

Dim Shared As String vErr(Any)
Dim Shared As Long vErrN

Private Sub VErrAdd(ByRef s As String)
    ReDim Preserve vErr(0 To vErrN)
    vErr(vErrN) = s
    vErrN += 1
End Sub

Private Function ListHas(ByRef lst As String, ByRef item As String) As Boolean
    Return InStr(" " & lst & " ", " " & item & " ") > 0
End Function

Private Function SquareList(ByRef s As String) As Boolean
    ' "e4 d5" or "e4:g d5:r"
    Dim As String t = Trim(s) & " "
    Dim As Long a = 1
    While a <= Len(t)
        Dim As Long b = InStr(a, t, " ")
        Dim As String w = Mid(t, a, b - a)
        If w <> "" Then
            Dim As Long cp = InStr(w, ":")
            Dim As String sqp = IIf(cp > 0, Left(w, cp - 1), w)
            If Len(sqp) = 4 Then
                If Sq_Parse(Left(sqp, 2)) < 0 OrElse Sq_Parse(Right(sqp, 2)) < 0 Then Return False
            ElseIf Len(sqp) <> 2 OrElse Sq_Parse(sqp) < 0 Then
                Return False
            End If
        End If
        a = b + 1
    Wend
    Return True
End Function

Private Function Cycle(ByVal li As Long, ByVal depth As Long) As Boolean
    If depth > cLesN Then Return True
    Dim As String r = Trim(cLes(li).requires) & " "
    Dim As Long a = 1
    While a <= Len(r)
        Dim As Long b = InStr(a, r, " ")
        Dim As String w = Mid(r, a, b - a)
        If w <> "" Then
            Dim As Long k = Course_FindLesson(w)
            If k >= 0 AndAlso Cycle(k, depth + 1) Then Return True
        End If
        a = b + 1
    Wend
    Return False
End Function

Private Function OptCount(ByRef s As String) As Long
    If Trim(s) = "" Then Return 0
    Dim As Long n = 1
    For i As Long = 0 To Len(s) - 1
        If s[i] = Asc("|") Then n += 1
    Next
    Return n
End Function

' Checks the loaded course with the rules; returns the number of problems.
Function Course_Validate(errs() As String) As Long
    vErrN = 0
    Erase vErr
    If cLoadErrs <> "" Then VErrAdd("load: " & cLoadErrs)
    For i As Long = 0 To cModN - 1
        With cMod(i)
            If .title(0) = "" OrElse .title(1) = "" Then VErrAdd("module " & .id & ": title missing in a language")
            If .desc(0) = "" OrElse .desc(1) = "" Then VErrAdd("module " & .id & ": description missing in a language")
        End With
        For j As Long = 0 To i - 1
            If cMod(j).id = cMod(i).id Then VErrAdd("module " & cMod(i).id & " defined twice")
        Next
    Next
    For li As Long = 0 To cLesN - 1
        With cLes(li)
            If .title(0) = "" OrElse .title(1) = "" Then VErrAdd("lesson " & .id & ": title missing in a language")
            If .isTest = 0 AndAlso (.objective(0) = "" OrElse .objective(1) = "") Then VErrAdd("lesson " & .id & ": objective missing in a language")
            If .stepCount = 0 Then VErrAdd("lesson " & .id & ": no steps")
            For j As Long = 0 To li - 1
                If cLes(j).id = .id Then VErrAdd("lesson " & .id & " defined twice")
            Next
            Dim As String r = Trim(.requires) & " "
            Dim As Long a = 1
            While a <= Len(r)
                Dim As Long b = InStr(a, r, " ")
                Dim As String w = Mid(r, a, b - a)
                If w <> "" AndAlso Course_FindLesson(w) < 0 Then VErrAdd("lesson " & .id & ": requires unknown lesson " & w)
                a = b + 1
            Wend
            If Cycle(li, 0) Then VErrAdd("lesson " & .id & ": prerequisites form a cycle")
            Dim As Long graded = 0, practice = 0
            For s As Long = 0 To .stepCount - 1
                Dim As CourseStep Ptr st = @cStep(.firstStep + s)
                Dim As String where = cStepFile(.firstStep + s) & ":" & st->lineNo & " (" & .id & " step " & (s + 1) & ")"
                If st->txt(0) = "" OrElse st->txt(1) = "" Then VErrAdd(where & ": text missing in a language")
                If st->graded Then graded += 1
                If st->kind <> STEP_TEXT Then practice += 1
                If (st->hint(0) = "") <> (st->hint(1) = "") Then VErrAdd(where & ": hint only in one language")
                If (st->okMsg(0) = "") <> (st->okMsg(1) = "") Then VErrAdd(where & ": ok text only in one language")
                If (st->wrongMsg(0) = "") <> (st->wrongMsg(1) = "") Then VErrAdd(where & ": wrong text only in one language")
                If (st->explain(0) = "") <> (st->explain(1) = "") Then VErrAdd(where & ": explanation only in one language")
                If st->marks <> "" AndAlso Not SquareList(st->marks) Then VErrAdd(where & ": bad marks '" & st->marks & "'")
                If st->arrows <> "" AndAlso Not SquareList(st->arrows) Then VErrAdd(where & ": bad arrows '" & st->arrows & "'")
                Dim As ChPos p
                Dim As Long hasPos = IIf(Course_StepPos(*st, p), 1, 0)
                If st->fen <> "" AndAlso hasPos = 0 Then VErrAdd(where & ": invalid FEN '" & st->fen & "'")
                Select Case st->kind
                Case STEP_SQUARE
                    If hasPos = 0 AndAlso st->fen <> "" Then VErrAdd(where & ": square step needs a valid board")
                    If st->expect = "" OrElse Not SquareList(st->expect) Then VErrAdd(where & ": square step needs squares in 'expect'")
                Case STEP_MOVE
                    If hasPos = 0 Then
                        VErrAdd(where & ": move step needs a valid FEN")
                    ElseIf st->lineMoves <> "" Then
                        Dim As ChPos q = p
                        Dim As String lm = Trim(st->lineMoves) & " "
                        Dim As Long a2 = 1, k = 0
                        While a2 <= Len(lm)
                            Dim As Long b2 = InStr(a2, lm, " ")
                            Dim As String w = Mid(lm, a2, b2 - a2)
                            If w <> "" Then
                                ' alternatives "a/b": each must be legal, only in the last move
                                If InStr(w, "/") > 0 AndAlso b2 < Len(lm) Then VErrAdd(where & ": alternatives only for the last move of a line")
                                Dim As String wl = w & "/"
                                Dim As Long a3 = 1
                                While a3 <= Len(wl)
                                    Dim As Long b3 = InStr(a3, wl, "/")
                                    Dim As ChMove m3
                                    If Not Mv_FromUCI(q, Mid(wl, a3, b3 - a3), m3) Then VErrAdd(where & ": illegal move '" & Mid(wl, a3, b3 - a3) & "' in line")
                                    a3 = b3 + 1
                                Wend
                                Dim As ChMove m
                                If Not Mv_FromUCI(q, Course_LineFirst(w), m) Then Exit While
                                Pos_MakeMove(q, m)
                                k += 1
                            End If
                            a2 = b2 + 1
                        Wend
                        If k Mod 2 = 0 Then VErrAdd(where & ": a line must end with the student's move")
                    Else
                        If st->expect = "" Then VErrAdd(where & ": move step needs 'expect' or 'line'")
                        ' every alternative must be solvable
                        Dim As String ex = st->expect & ","
                        Dim As Long a2 = 1
                        Dim As ChMoveList ml
                        Pos_GenLegal(p, ml)
                        While a2 <= Len(ex)
                            Dim As Long b2 = InStr(a2, ex, ",")
                            Dim As String alt = Trim(Mid(ex, a2, b2 - a2))
                            If alt <> "" Then
                                Dim As Long ok = 0
                                For q2 As Long = 0 To ml.count - 1
                                    If AltMatches(alt, p, ml.m(q2)) Then ok = 1: Exit For
                                Next
                                If ok = 0 Then VErrAdd(where & ": expectation '" & alt & "' matches no legal move")
                            End If
                            a2 = b2 + 1
                        Wend
                    End If
                    ' moves with specific feedback must be legal and must not be correct answers
                    If hasPos AndAlso st->specKeys <> "" Then
                        Dim As Long q3 = 2
                        While q3 < Len(st->specKeys)
                            Dim As Long e3 = InStr(q3, st->specKeys, "|")
                            Dim As String mk = Mid(st->specKeys, q3, e3 - q3)
                            Dim As ChMove m
                            If Not Mv_FromUCI(p, mk, m) Then
                                VErrAdd(where & ": feedback for illegal move '" & mk & "'")
                            ElseIf st->lineMoves = "" AndAlso Course_MatchMove(*st, p, m) Then
                                VErrAdd(where & ": feedback key '" & mk & "' is a correct answer")
                            End If
                            If Course_SpecificFeedback(*st, mk, 1) = "" OrElse Course_SpecificFeedback(*st, mk, 0) = "" Then VErrAdd(where & ": feedback for '" & mk & "' missing in a language")
                            q3 = e3 + 1
                        Wend
                    End If
                Case STEP_CHOICE
                    Dim As Long n0 = OptCount(st->opts(0)), n1 = OptCount(st->opts(1))
                    If n0 < 2 Then VErrAdd(where & ": a choice needs at least two options")
                    If n0 <> n1 Then VErrAdd(where & ": options differ between languages (" & n0 & "/" & n1 & ")")
                    If st->answer < 1 OrElse st->answer > n0 Then VErrAdd(where & ": answer out of range")
                Case STEP_PLAY
                    If hasPos = 0 Then VErrAdd(where & ": play step needs a valid FEN")
                    If st->goal <> "mate" AndAlso st->goal <> "promote" AndAlso st->goal <> "draw" Then VErrAdd(where & ": unknown goal '" & st->goal & "'")
                    If st->maxMoves < 1 OrElse st->maxMoves > 60 Then VErrAdd(where & ": play step needs 'moves' between 1 and 60")
                    If hasPos AndAlso Pos_Status(p) <> ST_NORMAL Then VErrAdd(where & ": play step starts in a finished position")
                End Select
            Next
            If .isTest = 0 AndAlso practice = 0 Then VErrAdd("lesson " & .id & ": no practice steps")
            If .isTest = 0 AndAlso graded = 0 Then VErrAdd("lesson " & .id & ": no graded exercise (assessment)")
        End With
    Next
    ReDim errs(0 To IIf(vErrN > 0, vErrN - 1, 0))
    For i As Long = 0 To vErrN - 1: errs(i) = vErr(i): Next
    Return vErrN
End Function
