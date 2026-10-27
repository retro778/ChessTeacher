' json.bas - JSON reader
#include once "json.bi"

Private Function AddNode(ByRef d As JsonDoc, ByVal kind As Long, ByVal parent As Long) As Long
    If d.count > UBound(d.nodes) Then ReDim Preserve d.nodes(0 To d.count * 2 + 16)
    Dim As Long n = d.count
    d.count += 1
    d.nodes(n).kind = kind
    d.nodes(n).key = "": d.nodes(n).sval = ""
    d.nodes(n).parent = parent
    d.nodes(n).firstChild = -1: d.nodes(n).nextSibling = -1: d.nodes(n).childCount = 0
    If parent >= 0 Then
        ' append as last child
        If d.nodes(parent).firstChild < 0 Then
            d.nodes(parent).firstChild = n
        Else
            Dim As Long c = d.nodes(parent).firstChild
            While d.nodes(c).nextSibling >= 0: c = d.nodes(c).nextSibling: Wend
            d.nodes(c).nextSibling = n
        End If
        d.nodes(parent).childCount += 1
    End If
    Return n
End Function

Private Function Utf8Of(ByVal cp As Long) As String
    If cp < &h80 Then Return Chr(cp)
    If cp < &h800 Then Return Chr(&hC0 Or (cp Shr 6), &h80 Or (cp And &h3F))
    If cp < &h10000 Then Return Chr(&hE0 Or (cp Shr 12), &h80 Or ((cp Shr 6) And &h3F), &h80 Or (cp And &h3F))
    Return Chr(&hF0 Or (cp Shr 18), &h80 Or ((cp Shr 12) And &h3F), &h80 Or ((cp Shr 6) And &h3F), &h80 Or (cp And &h3F))
End Function

Private Sub SkipWs(ByRef t As String, ByRef i As Long)
    While i < Len(t)
        Dim As Long c = t[i]
        If c <> 32 AndAlso c <> 9 AndAlso c <> 10 AndAlso c <> 13 Then Exit While
        i += 1
    Wend
End Sub

Private Function Hex4(ByRef t As String, ByVal i As Long, ByRef v As Long) As Boolean
    If i + 4 > Len(t) Then Return False
    v = 0
    For k As Long = 0 To 3
        Dim As Long c = t[i + k], h
        Select Case c
        Case 48 To 57: h = c - 48
        Case 65 To 70: h = c - 55
        Case 97 To 102: h = c - 87
        Case Else: Return False
        End Select
        v = v * 16 + h
    Next
    Return True
End Function

' i points at the opening quote; on return just after the closing quote
Private Function ParseString(ByRef t As String, ByRef i As Long, ByRef res As String) As Boolean
    res = ""
    i += 1
    Dim As Long start = i
    While i < Len(t)
        Dim As Long c = t[i]
        If c = 34 Then
            res &= Mid(t, start + 1, i - start)
            i += 1
            Return True
        ElseIf c = 92 Then
            res &= Mid(t, start + 1, i - start)
            If i + 1 >= Len(t) Then Return False
            Dim As Long e = t[i + 1]
            i += 2
            Select Case e
            Case 34: res &= Chr(34)
            Case 92: res &= "\"
            Case 47: res &= "/"
            Case 98: res &= Chr(8)
            Case 102: res &= Chr(12)
            Case 110: res &= Chr(10)
            Case 114: res &= Chr(13)
            Case 116: res &= Chr(9)
            Case 117
                Dim As Long v
                If Not Hex4(t, i, v) Then Return False
                i += 4
                ' surrogate pair
                If v >= &hD800 AndAlso v <= &hDBFF AndAlso i + 6 <= Len(t) AndAlso t[i] = 92 AndAlso t[i + 1] = 117 Then
                    Dim As Long lo
                    If Hex4(t, i + 2, lo) AndAlso lo >= &hDC00 AndAlso lo <= &hDFFF Then
                        v = &h10000 + ((v - &hD800) Shl 10) + (lo - &hDC00)
                        i += 6
                    End If
                End If
                If v >= &hD800 AndAlso v <= &hDFFF Then v = &hFFFD
                res &= Utf8Of(v)
            Case Else
                Return False
            End Select
            start = i
        ElseIf c < 32 Then
            Return False
        Else
            i += 1
        End If
    Wend
    Return False
End Function

Private Function ParseValue(ByRef t As String, ByRef i As Long, ByRef d As JsonDoc, ByVal parent As Long, ByRef key As String, ByVal depth As Long) As Long
    If depth > 64 Then d.err = "too deep": Return -1
    SkipWs(t, i)
    If i >= Len(t) Then d.err = "unexpected end": Return -1
    Dim As Long c = t[i]
    Dim As Long n
    Select Case c
    Case 123 ' {
        n = AddNode(d, JT_OBJ, parent): d.nodes(n).key = key
        i += 1
        SkipWs(t, i)
        If i < Len(t) AndAlso t[i] = 125 Then i += 1: Return n
        Do
            SkipWs(t, i)
            If i >= Len(t) OrElse t[i] <> 34 Then d.err = "member name expected": Return -1
            Dim As String k
            If Not ParseString(t, i, k) Then d.err = "bad string": Return -1
            SkipWs(t, i)
            If i >= Len(t) OrElse t[i] <> 58 Then d.err = "':' expected": Return -1
            i += 1
            If ParseValue(t, i, d, n, k, depth + 1) < 0 Then Return -1
            SkipWs(t, i)
            If i < Len(t) AndAlso t[i] = 44 Then i += 1: Continue Do
            If i < Len(t) AndAlso t[i] = 125 Then i += 1: Exit Do
            d.err = "',' or '}' expected": Return -1
        Loop
        Return n
    Case 91 ' [
        n = AddNode(d, JT_ARR, parent): d.nodes(n).key = key
        i += 1
        SkipWs(t, i)
        If i < Len(t) AndAlso t[i] = 93 Then i += 1: Return n
        Do
            If ParseValue(t, i, d, n, "", depth + 1) < 0 Then Return -1
            SkipWs(t, i)
            If i < Len(t) AndAlso t[i] = 44 Then i += 1: Continue Do
            If i < Len(t) AndAlso t[i] = 93 Then i += 1: Exit Do
            d.err = "',' or ']' expected": Return -1
        Loop
        Return n
    Case 34
        Dim As String s
        If Not ParseString(t, i, s) Then d.err = "bad string": Return -1
        n = AddNode(d, JT_STR, parent): d.nodes(n).key = key: d.nodes(n).sval = s
        Return n
    Case 116, 102 ' true false
        If Mid(t, i + 1, 4) = "true" Then
            n = AddNode(d, JT_BOOL, parent): d.nodes(n).sval = "true": i += 4
        ElseIf Mid(t, i + 1, 5) = "false" Then
            n = AddNode(d, JT_BOOL, parent): d.nodes(n).sval = "false": i += 5
        Else
            d.err = "bad literal": Return -1
        End If
        d.nodes(n).key = key
        Return n
    Case 110
        If Mid(t, i + 1, 4) <> "null" Then d.err = "bad literal": Return -1
        n = AddNode(d, JT_NULL, parent): d.nodes(n).key = key: i += 4
        Return n
    Case 45, 48 To 57
        Dim As Long st = i
        i += 1
        While i < Len(t)
            Dim As Long q = t[i]
            If (q >= 48 AndAlso q <= 57) OrElse q = 46 OrElse q = 101 OrElse q = 69 OrElse q = 43 OrElse q = 45 Then i += 1 Else Exit While
        Wend
        n = AddNode(d, JT_NUM, parent): d.nodes(n).key = key: d.nodes(n).sval = Mid(t, st + 1, i - st)
        Return n
    End Select
    d.err = "unexpected character at " & i
    Return -1
End Function

Function Json_Parse(ByRef text As String, ByRef d As JsonDoc) As Boolean
    Erase d.nodes
    d.count = 0: d.err = ""
    Dim As Long i = 0
    ' a UTF-8 byte order mark is allowed
    If Left(text, 3) = Chr(&hEF, &hBB, &hBF) Then i = 3
    If ParseValue(text, i, d, -1, "", 0) <> 0 Then
        If d.err = "" Then d.err = "no value"
        Return False
    End If
    SkipWs(text, i)
    If i < Len(text) Then d.err = "text after the value": Return False
    Return True
End Function

' member of an object (-1 if missing)
Function Json_Get(ByRef d As JsonDoc, ByVal node As Long, ByRef key As String) As Long
    If node < 0 OrElse node >= d.count OrElse d.nodes(node).kind <> JT_OBJ Then Return -1
    Dim As Long c = d.nodes(node).firstChild
    While c >= 0
        If d.nodes(c).key = key Then Return c
        c = d.nodes(c).nextSibling
    Wend
    Return -1
End Function

' element of an array (-1 if missing)
Function Json_At(ByRef d As JsonDoc, ByVal node As Long, ByVal idx As Long) As Long
    If node < 0 OrElse node >= d.count OrElse d.nodes(node).kind <> JT_ARR Then Return -1
    Dim As Long c = d.nodes(node).firstChild, k = 0
    While c >= 0
        If k = idx Then Return c
        c = d.nodes(c).nextSibling
        k += 1
    Wend
    Return -1
End Function

Function Json_Str(ByRef d As JsonDoc, ByVal node As Long) As String
    If node < 0 OrElse node >= d.count Then Return ""
    Return d.nodes(node).sval
End Function

' "a.b.0.c" from the root (numbers index arrays)
Function Json_Path(ByRef d As JsonDoc, ByRef path As String) As Long
    If d.count = 0 Then Return -1
    Dim As Long n = 0
    Dim As String p = path & "."
    Dim As Long a = 1
    While a <= Len(p)
        Dim As Long b = InStr(a, p, ".")
        Dim As String seg = Mid(p, a, b - a)
        a = b + 1
        If seg = "" Then Continue While
        If d.nodes(n).kind = JT_ARR Then
            n = Json_At(d, n, ValInt(seg))
        Else
            n = Json_Get(d, n, seg)
        End If
        If n < 0 Then Return -1
    Wend
    Return n
End Function

' JSON string literal (with quotes); control characters escaped, UTF-8 passed through
Function Json_Escape(ByRef s As String) As String
    Dim As String r = Chr(34)
    For i As Long = 0 To Len(s) - 1
        Dim As Long c = s[i]
        Select Case c
        Case 34: r &= "\" & Chr(34)
        Case 92: r &= "\\"
        Case 10: r &= "\n"
        Case 13: r &= "\r"
        Case 9: r &= "\t"
        Case Is < 32: r &= "\u00" & LCase(Hex(c, 2))
        Case Else: r &= Chr(c)
        End Select
    Next
    Return r & Chr(34)
End Function
