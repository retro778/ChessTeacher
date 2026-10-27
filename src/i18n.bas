' i18n.bas - translation tables
#include once "i18n.bi"
#include once "storage.bi"

Const TBL_SIZE = 8192

Type LangTable
    keys(Any) As String
    vals(Any) As String
    slot(Any) As Long       ' hash slot -> index + 1
    n As Long
End Type

Dim Shared As LangTable gLang(0 To LANG_COUNT - 1)
Dim Shared As Long gCurLang = LANG_EN

Private Function HashStr(ByRef s As String) As ULong
    Dim As ULong h = 2166136261
    For i As Long = 0 To Len(s) - 1
        h = (h Xor s[i]) * 16777619
    Next
    Return h
End Function

Function Str_Unescape(ByRef s As String) As String
    If InStr(s, "\") = 0 Then Return s
    Dim As String r
    Dim As Long i = 0
    While i < Len(s)
        If s[i] = Asc("\") AndAlso i + 1 < Len(s) Then
            Select Case s[i + 1]
            Case Asc("n"): r &= !"\n"
            Case Asc("t"): r &= !"\t"
            Case Asc("\"): r &= "\"
            Case Else: r &= Chr(s[i], s[i + 1])
            End Select
            i += 2
        Else
            r &= Chr(s[i])
            i += 1
        End If
    Wend
    Return r
End Function

Private Sub Tbl_Reset(ByRef t As LangTable)
    Erase t.keys: Erase t.vals
    ReDim t.slot(0 To TBL_SIZE - 1)
    t.n = 0
End Sub

Private Sub Tbl_Set(ByRef t As LangTable, ByRef k As String, ByRef v As String)
    Dim As ULong h = HashStr(k) And (TBL_SIZE - 1)
    While t.slot(h) <> 0
        If t.keys(t.slot(h) - 1) = k Then t.vals(t.slot(h) - 1) = v: Exit Sub
        h = (h + 1) And (TBL_SIZE - 1)
    Wend
    If t.n >= TBL_SIZE - 1 Then Exit Sub
    If t.n > UBound(t.keys) Then
        ReDim Preserve t.keys(0 To t.n * 2 + 64)
        ReDim Preserve t.vals(0 To t.n * 2 + 64)
    End If
    t.keys(t.n) = k
    t.vals(t.n) = v
    t.n += 1
    t.slot(h) = t.n
End Sub

Private Function Tbl_Get(ByRef t As LangTable, ByRef k As String, ByRef v As String) As Boolean
    If t.n = 0 Then Return False
    Dim As ULong h = HashStr(k) And (TBL_SIZE - 1)
    While t.slot(h) <> 0
        If t.keys(t.slot(h) - 1) = k Then v = t.vals(t.slot(h) - 1): Return True
        h = (h + 1) And (TBL_SIZE - 1)
    Wend
    Return False
End Function

Private Function LoadFile(ByRef t As LangTable, ByRef path As String) As Boolean
    Dim As String c
    If Not File_ReadAll(path, c) Then Return False
    ' strip UTF-8 BOM
    If Left(c, 3) = Chr(&hEF, &hBB, &hBF) Then c = Mid(c, 4)
    Dim As Long i = 1
    While i <= Len(c)
        Dim As Long j = InStr(i, c, !"\n")
        If j = 0 Then j = Len(c) + 1
        Dim As String ln = Mid(c, i, j - i)
        i = j + 1
        If Right(ln, 1) = !"\r" Then ln = Left(ln, Len(ln) - 1)
        Dim As String tl = LTrim(ln)
        If tl = "" OrElse Left(tl, 1) = "#" Then Continue While
        Dim As Long eq = InStr(tl, "=")
        If eq = 0 Then Continue While
        Dim As String k = RTrim(Left(tl, eq - 1))
        Dim As String v = Mid(tl, eq + 1)
        If Left(v, 1) = " " Then v = Mid(v, 2)
        Tbl_Set(t, k, Str_Unescape(RTrim(v, Any !" \t")))
    Wend
    Return True
End Function

Function I18n_Load(ByRef langDir As String) As Boolean
    Dim As Long ok = 1
    For L As Long = 0 To LANG_COUNT - 1
        Tbl_Reset(gLang(L))
        Dim As String p = Path_Join(langDir, I18n_Code(L) & ".txt")
        If Not LoadFile(gLang(L), p) Then
            Log_Msg("Missing translation file " & p)
            ok = 0
        End If
    Next
    Return ok <> 0
End Function

Sub I18n_SetLang(ByVal lang As Long)
    If lang >= 0 AndAlso lang < LANG_COUNT Then gCurLang = lang
End Sub

Function I18n_Lang() As Long
    Return gCurLang
End Function

Function I18n_Code(ByVal lang As Long) As String
    If lang = LANG_HE Then Return "he"
    Return "en"
End Function

Function I18n_FromCode(ByRef code As String) As Long
    If LCase(code) = "he" Then Return LANG_HE
    Return LANG_EN
End Function

Function I18n_IsRTL() As Boolean
    Return gCurLang = LANG_HE
End Function

Function TrL(ByRef key As String, ByVal lang As Long) As String
    Dim As String v
    If CBool(lang >= 0 AndAlso lang < LANG_COUNT) AndAlso Tbl_Get(gLang(lang), key, v) Then Return v
    If Tbl_Get(gLang(LANG_EN), key, v) Then Return v
    Return key
End Function

Function Tr(ByRef key As String) As String
    Return TrL(key, gCurLang)
End Function

Function TrF(ByRef key As String, ByRef a1 As String, ByRef a2 As String = "", ByRef a3 As String = "") As String
    Dim As String s = Tr(key)
    Dim As String args(1 To 3) = {a1, a2, a3}
    For k As Long = 1 To 3
        Dim As String tag = "{" & k & "}"
        Dim As Long p = InStr(s, tag)
        While p > 0
            s = Left(s, p - 1) & args(k) & Mid(s, p + 3)
            p = InStr(p + Len(args(k)), s, tag)
        Wend
    Next
    Return s
End Function

Function I18n_Has(ByRef key As String, ByVal lang As Long) As Boolean
    Dim As String v
    Return Tbl_Get(gLang(lang), key, v)
End Function

Function I18n_KeyCount(ByVal lang As Long) As Long
    Return gLang(lang).n
End Function

Function I18n_KeyAt(ByVal lang As Long, ByVal i As Long) As String
    If i < 0 OrElse i >= gLang(lang).n Then Return ""
    Return gLang(lang).keys(i)
End Function
