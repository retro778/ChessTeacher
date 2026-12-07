' keystore.bas - secure key storage with session-only fallback
#include once "keystore.bi"

Dim Shared As String sessProv(0 To 7), sessKey(0 To 7)
Declare Sub Key_InvalidateCache()

Sub Key_SetSession(ByRef provider As String, ByRef secret As String)
    For i As Long = 0 To 7
        If sessProv(i) = provider OrElse sessProv(i) = "" Then sessProv(i) = provider: sessKey(i) = secret: Exit Sub
    Next
End Sub

Sub Key_ForgetSession(ByRef provider As String)
    For i As Long = 0 To 7
        If sessProv(i) = provider Then
            ' overwrite before releasing
            If Len(sessKey(i)) > 0 Then Mid(sessKey(i), 1) = String(Len(sessKey(i)), "x")
            sessKey(i) = "": sessProv(i) = ""
        End If
    Next
End Sub

#ifdef __FB_WIN32__
#include once "windows.bi"

Type CredW
    flags As ULong
    typ As ULong
    targetName As WString Ptr
    comment As WString Ptr
    lastWrittenLo As ULong
    lastWrittenHi As ULong
    blobSize As ULong
    blob As UByte Ptr
    persist As ULong
    attrCount As ULong
    attrs As Any Ptr
    targetAlias As WString Ptr
    userName As WString Ptr
End Type

Dim Shared As Any Ptr advLib
Dim Shared As Function Stdcall (ByVal As CredW Ptr, ByVal As ULong) As Long pCredWrite
Dim Shared As Function Stdcall (ByVal As WString Ptr, ByVal As ULong, ByVal As ULong, ByVal As CredW Ptr Ptr) As Long pCredRead
Dim Shared As Function Stdcall (ByVal As WString Ptr, ByVal As ULong, ByVal As ULong) As Long pCredDelete
Dim Shared As Sub Stdcall (ByVal As Any Ptr) pCredFree

Private Function LoadAdv() As Boolean
    If advLib Then Return True
    advLib = DyLibLoad("advapi32.dll")
    If advLib = 0 Then Return False
    pCredWrite = DyLibSymbol(advLib, "CredWriteW"): pCredRead = DyLibSymbol(advLib, "CredReadW")
    pCredDelete = DyLibSymbol(advLib, "CredDeleteW"): pCredFree = DyLibSymbol(advLib, "CredFree")
    If pCredWrite = 0 OrElse pCredRead = 0 OrElse pCredDelete = 0 OrElse pCredFree = 0 Then DyLibFree(advLib): advLib = 0: Return False
    Return True
End Function

Private Function Target(ByRef provider As String) As WString Ptr
    Dim As String t = "ChessTeacher/" & provider
    Dim As Long n = MultiByteToWideChar(CP_UTF8, 0, StrPtr(t), -1, 0, 0)
    Dim As WString Ptr w = Callocate((n + 2) * SizeOf(WString))
    MultiByteToWideChar(CP_UTF8, 0, StrPtr(t), -1, w, n)
    Return w
End Function

Function Key_SecureAvailable() As Boolean
    Return LoadAdv()
End Function

Function Key_SecureName() As String
    Return "Windows Credential Manager"
End Function

Function Key_StoreSecure(ByRef provider As String, ByRef secret As String) As Boolean
    Key_InvalidateCache()
    If Not LoadAdv() Then Return False
    Dim As CredW c
    Dim As WString Ptr t = Target(provider)
    c.typ = 1                ' CRED_TYPE_GENERIC
    c.targetName = t
    c.blobSize = Len(secret)
    c.blob = StrPtr(secret)
    c.persist = 2            ' CRED_PERSIST_LOCAL_MACHINE
    Dim As Long ok = pCredWrite(@c, 0)
    Deallocate(t)
    Return ok <> 0
End Function

Function Key_LoadSecure(ByRef provider As String, ByRef secret As String) As Boolean
    secret = ""
    If Not LoadAdv() Then Return False
    Dim As WString Ptr t = Target(provider)
    Dim As CredW Ptr pc = 0
    Dim As Long ok = pCredRead(t, 1, 0, @pc)
    Deallocate(t)
    If ok = 0 OrElse pc = 0 Then Return False
    If pc->blobSize > 0 AndAlso pc->blob <> 0 Then
        secret = Space(pc->blobSize)
        For k As Long = 0 To pc->blobSize - 1: secret[k] = pc->blob[k]: Next
    End If
    pCredFree(pc)
    Return secret <> ""
End Function

Function Key_DeleteSecure(ByRef provider As String) As Boolean
    Key_InvalidateCache()
    If Not LoadAdv() Then Return False
    Dim As WString Ptr t = Target(provider)
    Dim As Long ok = pCredDelete(t, 1, 0)
    Deallocate(t)
    Return ok <> 0
End Function

#else
' ---------------- Linux: libsecret (Secret Service) ----------------

Type SecretAttr
    nm As ZString Ptr
    typ As Long
End Type

Type SecretSchemaT
    nm As ZString Ptr
    flags As Long
    attrs(0 To 31) As SecretAttr
    reserved As Long
    r1 As Any Ptr
    r2 As Any Ptr
    r3 As Any Ptr
    r4 As Any Ptr
    r5 As Any Ptr
    r6 As Any Ptr
    r7 As Any Ptr
End Type

Type GErrorT
    domain As ULong
    code As Long
    message As ZString Ptr
End Type

Dim Shared As Any Ptr secLib, glibLib
Dim Shared As Function Cdecl (ByVal As SecretSchemaT Ptr, ByVal As ZString Ptr, ByVal As ZString Ptr, ByVal As ZString Ptr, ByVal As Any Ptr, ByVal As GErrorT Ptr Ptr, ...) As Long pStore
Dim Shared As Function Cdecl (ByVal As SecretSchemaT Ptr, ByVal As Any Ptr, ByVal As GErrorT Ptr Ptr, ...) As ZString Ptr pLookup
Dim Shared As Function Cdecl (ByVal As SecretSchemaT Ptr, ByVal As Any Ptr, ByVal As GErrorT Ptr Ptr, ...) As Long pClear
Dim Shared As Sub Cdecl (ByVal As ZString Ptr) pFree
Dim Shared As Sub Cdecl (ByVal As GErrorT Ptr) pErrFree
Dim Shared As SecretSchemaT schema
Dim Shared As ZString * 32 schemaName = "org.chessteacher.ApiKey"
Dim Shared As ZString * 16 attrName = "provider"
Dim Shared As ZString * 16 collDefault = "default"
Dim Shared As Long secTried, secOk

Private Function LoadSecret() As Boolean
    If secTried Then Return secOk <> 0
    secTried = 1
    secLib = DyLibLoad("libsecret-1.so.0")
    If secLib = 0 Then Return False
    glibLib = DyLibLoad("libglib-2.0.so.0")
    pStore = DyLibSymbol(secLib, "secret_password_store_sync")
    pLookup = DyLibSymbol(secLib, "secret_password_lookup_sync")
    pClear = DyLibSymbol(secLib, "secret_password_clear_sync")
    pFree = DyLibSymbol(secLib, "secret_password_free")
    If glibLib Then pErrFree = DyLibSymbol(glibLib, "g_error_free")
    If pStore = 0 OrElse pLookup = 0 OrElse pClear = 0 OrElse pFree = 0 Then Return False
    schema.nm = @schemaName
    schema.flags = 0
    schema.attrs(0).nm = @attrName
    schema.attrs(0).typ = 0          ' SECRET_SCHEMA_ATTRIBUTE_STRING
    schema.attrs(1).nm = 0
    secOk = 1
    Return True
End Function

Private Sub DropError(ByRef e As GErrorT Ptr)
    If e <> 0 AndAlso pErrFree <> 0 Then pErrFree(e)
    e = 0
End Sub

' available = the library exists and a Secret Service answers (a lookup without error)
Function Key_SecureAvailable() As Boolean
    If Not LoadSecret() Then Return False
    Static As Long probed, answer
    If probed Then Return answer <> 0
    probed = 1
    Dim As GErrorT Ptr e = 0
    Dim As String probe = "__probe__"
    Dim As ZString Ptr r = pLookup(@schema, 0, @e, @attrName, StrPtr(probe), CPtr(Any Ptr, 0))
    If r Then pFree(r)
    answer = IIf(e = 0, 1, 0)
    DropError(e)
    Return answer <> 0
End Function

Function Key_SecureName() As String
    Return "Secret Service (libsecret)"
End Function

Function Key_StoreSecure(ByRef provider As String, ByRef secret As String) As Boolean
    Key_InvalidateCache()
    If Not Key_SecureAvailable() Then Return False
    Dim As GErrorT Ptr e = 0
    ' online play keeps its session token under "online:<server>" (a login, not an API key)
    Dim As String label = IIf(Left(provider, 7) = "online:", "Chess Teacher - online login (" & Mid(provider, 8) & ")", "Chess Teacher - " & provider & " API key")
    Dim As Long ok = pStore(@schema, @collDefault, StrPtr(label), StrPtr(secret), 0, @e, @attrName, StrPtr(provider), CPtr(Any Ptr, 0))
    DropError(e)
    Return ok <> 0
End Function

Function Key_LoadSecure(ByRef provider As String, ByRef secret As String) As Boolean
    secret = ""
    If Not Key_SecureAvailable() Then Return False
    Dim As GErrorT Ptr e = 0
    Dim As ZString Ptr r = pLookup(@schema, 0, @e, @attrName, StrPtr(provider), CPtr(Any Ptr, 0))
    DropError(e)
    If r = 0 Then Return False
    secret = *r
    pFree(r)
    Return secret <> ""
End Function

Function Key_DeleteSecure(ByRef provider As String) As Boolean
    Key_InvalidateCache()
    If Not Key_SecureAvailable() Then Return False
    Dim As GErrorT Ptr e = 0
    Dim As Long ok = pClear(@schema, 0, @e, @attrName, StrPtr(provider), CPtr(Any Ptr, 0))
    DropError(e)
    Return ok <> 0
End Function
#endif

' cache of secure-store lookups (one D-Bus / Credential Manager call per provider, not per frame)
Dim Shared As String cacheProv(0 To 7), cacheKey(0 To 7)
Dim Shared As Long cacheN

Sub Key_InvalidateCache()
    For i As Long = 0 To cacheN - 1: cacheKey(i) = "": cacheProv(i) = "": Next
    cacheN = 0
End Sub

' the session key first (entered in this session), then the secure store
Function Key_Get(ByRef provider As String, ByRef secret As String) As Long
    For i As Long = 0 To 7
        If sessProv(i) = provider AndAlso sessKey(i) <> "" Then secret = sessKey(i): Return 1
    Next
    For i As Long = 0 To cacheN - 1
        If cacheProv(i) = provider Then secret = cacheKey(i): Return IIf(secret <> "", 2, 0)
    Next
    Dim As Long found = IIf(Key_LoadSecure(provider, secret), 1, 0)
    If cacheN < 8 Then cacheProv(cacheN) = provider: cacheKey(cacheN) = IIf(found, secret, ""): cacheN += 1
    If found Then Return 2
    secret = ""
    Return 0
End Function
