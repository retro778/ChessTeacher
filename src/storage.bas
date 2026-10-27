' storage.bas - file helpers, atomic saves and application paths
#include once "storage.bi"
#include once "dir.bi"
#include once "file.bi"

#ifdef __FB_WIN32__
Const PATH_SEP = "\"
#else
Const PATH_SEP = "/"
#endif

Dim Shared As String gResDir, gDataDir

Function Path_Join(ByRef a As String, ByRef b As String) As String
    If a = "" Then Return b
    Dim As String last = Right(a, 1)
    If last = "/" OrElse last = "\" Then Return a & b
    Return a & PATH_SEP & b
End Function

Function File_Exists(ByRef p As String) As Boolean
    Return FileExists(p)
End Function

Function Dir_Exists(ByRef p As String) As Boolean
    Dim As String q = p
    While Len(q) > 1 AndAlso (Right(q, 1) = "/" OrElse Right(q, 1) = "\")
        q = Left(q, Len(q) - 1)
    Wend
    Return Dir(q, fbDirectory) <> ""
End Function

Function Dir_Make(ByRef p As String) As Boolean
    If Dir_Exists(p) Then Return True
    ' create parents first
    Dim As Long i = Len(p)
    While i > 1 AndAlso Mid(p, i, 1) <> "/" AndAlso Mid(p, i, 1) <> "\": i -= 1: Wend
    If i > 1 Then
        Dim As String parent = Left(p, i - 1)
        If Right(parent, 1) <> ":" AndAlso Not Dir_Exists(parent) Then Dir_Make(parent)
    End If
    MkDir(p)
    Return Dir_Exists(p)
End Function

Function File_ReadAll(ByRef p As String, ByRef content As String) As Boolean
    content = ""
    If Not FileExists(p) Then Return False
    Dim As Long f = FreeFile
    If Open(p For Binary Access Read As #f) <> 0 Then Return False
    Dim As LongInt n = LOF(f)
    If n > 0 Then
        content = Space(CLng(n))
        Get #f, , content
    End If
    Close #f
    Return True
End Function

Function File_WriteAll(ByRef p As String, ByRef content As String) As Boolean
    If FileExists(p) Then Kill p
    Dim As Long f = FreeFile
    If Open(p For Binary Access Write As #f) <> 0 Then Return False
    If Len(content) > 0 Then Put #f, , content
    Close #f
    Return True
End Function

Function File_Delete(ByRef p As String) As Boolean
    If Not FileExists(p) Then Return True
    Return Kill(p) = 0
End Function

Function File_Copy(ByRef src As String, ByRef dst As String) As Boolean
    Dim As String c
    If Not File_ReadAll(src, c) Then Return False
    Return File_WriteAll(dst, c)
End Function

Function Dir_List(ByRef dirPath As String, ByRef pattern As String, names() As String) As Long
    Dim As Long n = 0
    ReDim names(0 To 15)
    Dim As String f = Dir(Path_Join(dirPath, pattern), fbNormal)
    While f <> ""
        If n > UBound(names) Then ReDim Preserve names(0 To n * 2)
        names(n) = f
        n += 1
        f = Dir()
    Wend
    ' sort by name
    For i As Long = 1 To n - 1
        Dim As Long j = i
        While j > 0 AndAlso names(j - 1) > names(j)
            Swap names(j - 1), names(j)
            j -= 1
        Wend
    Next
    Return n
End Function

Dim Shared As ULong crcTable(0 To 255)
Dim Shared As Long crcReady

Function Crc32_Of(ByRef s As String) As ULong
    If crcReady = 0 Then
        For i As Long = 0 To 255
            Dim As ULong c = i
            For k As Long = 0 To 7
                If c And 1 Then c = &hEDB88320 Xor (c Shr 1) Else c = c Shr 1
            Next
            crcTable(i) = c
        Next
        crcReady = 1
    End If
    Dim As ULong crc = &hFFFFFFFF
    For i As Long = 0 To Len(s) - 1
        crc = crcTable((crc Xor s[i]) And 255) Xor (crc Shr 8)
    Next
    Return crc Xor &hFFFFFFFF
End Function

Function Store_WriteAtomic(ByRef p As String, ByRef content As String) As Boolean
    Dim As String tmp = p & ".tmp", bak = p & ".bak"
    If Not File_WriteAll(tmp, content) Then Return False
    ' verify what reached the disk before replacing anything
    Dim As String chk
    If Not File_ReadAll(tmp, chk) OrElse chk <> content Then
        File_Delete(tmp)
        Return False
    End If
    If FileExists(p) Then
        File_Delete(bak)
        If Name(p, bak) <> 0 Then
            ' could not move the old file aside: overwrite in place as a last resort
            If Not File_WriteAll(p, content) Then Return False
            File_Delete(tmp)
            Return True
        End If
    End If
    If Name(tmp, p) <> 0 Then
        ' restore the previous version
        If FileExists(bak) AndAlso Not FileExists(p) Then Name(bak, p)
        Return False
    End If
    Return True
End Function

Function Store_WriteChecked(ByRef p As String, ByRef content As String) As Boolean
    Dim As String hdr = "#CTSUM " & Hex(Crc32_Of(content), 8) & " " & Len(content) & !"\n"
    Return Store_WriteAtomic(p, hdr & content)
End Function

Private Function ParseChecked(ByRef raw As String, ByRef content As String) As Boolean
    If Left(raw, 7) <> "#CTSUM " Then Return False
    Dim As Long nl = InStr(raw, !"\n")
    If nl = 0 Then Return False
    Dim As String hdr = Mid(raw, 8, nl - 8)
    Dim As Long sp = InStr(hdr, " ")
    If sp = 0 Then Return False
    Dim As String body = Mid(raw, nl + 1)
    If ValInt(Mid(hdr, sp + 1)) <> Len(body) Then Return False
    If UCase(Left(hdr, sp - 1)) <> Hex(Crc32_Of(body), 8) Then Return False
    content = body
    Return True
End Function

Function Store_ReadChecked(ByRef p As String, ByRef content As String) As Long
    Dim As String raw
    content = ""
    If File_ReadAll(p, raw) AndAlso ParseChecked(raw, content) Then Return 0
    If File_ReadAll(p & ".bak", raw) AndAlso ParseChecked(raw, content) Then
        Log_Msg("Recovered " & p & " from its backup copy")
        Return 1
    End If
    content = ""
    Return -1
End Function

Sub App_InitPaths(ByRef overrideDataDir As String)
    gResDir = ExePath()
    If overrideDataDir <> "" Then
        gDataDir = overrideDataDir
    ElseIf FileExists(Path_Join(gResDir, "portable.txt")) Then
        gDataDir = Path_Join(gResDir, "userdata")
    Else
#ifdef __FB_WIN32__
        Dim As String ad = Environ("APPDATA")
        If ad = "" Then ad = gResDir
        gDataDir = Path_Join(ad, "ChessTeacher")
#else
        Dim As String xd = Environ("XDG_DATA_HOME")
        If xd = "" Then xd = Environ("HOME") & "/.local/share"
        gDataDir = Path_Join(xd, "chess-teacher")
#endif
    End If
    Dir_Make(gDataDir)
    Dir_Make(Path_Join(gDataDir, "saves"))
    Dir_Make(Path_Join(gDataDir, "exports"))
    Dir_Make(Path_Join(gDataDir, "games"))
    Dir_Make(Path_Join(gDataDir, "backups"))
End Sub

Function App_ResDir() As String
    Return gResDir
End Function

Function App_DataDir() As String
    Return gDataDir
End Function

' Log file in the data directory. Never pass secrets (API keys) to this.
Sub Log_Msg(ByRef msg As String)
    If gDataDir = "" Then Exit Sub
    Dim As String p = Path_Join(gDataDir, "chessteacher.log")
    Dim As Long f = FreeFile
    If FileLen(p) > 512 * 1024 Then File_Delete(p)
    If Open(p For Append As #f) = 0 Then
        Print #f, Date & " " & Time & "  " & msg
        Close #f
    End If
End Sub
