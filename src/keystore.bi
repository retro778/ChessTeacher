' keystore.bi - API keys for the optional AI providers (GUI-free).
' Keys are kept in the operating system's credential store when one is available (Linux: Secret
' Service via libsecret; Windows: Credential Manager), otherwise only for the current session.
' Keys are never written to the program's own files and never passed to the log.
#pragma once

Declare Function Key_SecureAvailable() As Boolean
Declare Function Key_SecureName() As String
Declare Function Key_StoreSecure(ByRef provider As String, ByRef secret As String) As Boolean
Declare Function Key_LoadSecure(ByRef provider As String, ByRef secret As String) As Boolean
Declare Function Key_DeleteSecure(ByRef provider As String) As Boolean
Declare Sub Key_SetSession(ByRef provider As String, ByRef secret As String)
Declare Function Key_Get(ByRef provider As String, ByRef secret As String) As Long
Declare Sub Key_ForgetSession(ByRef provider As String)
' Key_Get result: 0 = none, 1 = session key, 2 = from the secure store
