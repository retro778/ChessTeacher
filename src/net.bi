' net.bi - secure WebSocket connection for online play (GUI-free).
' Ported from Beginner Chess (the user's own program, MIT) and adapted: errors are translation keys.
'
' Libraries (loaded at run time, nothing to link):
'   Linux:   libcurl >= 8.11 (libcurl.so.4) - its WebSocket API
'   Windows: WinHTTP (winhttp.dll, Windows 8 and later)
' TLS certificates are always verified. wss:// is required, except ws:// to localhost (tests).
' CHESSTEACHER_CAFILE=<file> (Linux) adds a CA file to trust (tests with their own CA).
'
' Concurrency: a worker thread (Windows: plus a sender thread) runs the connection. The program
' only calls the functions below; they exchange complete text messages through two mutex-protected
' queues and never block on the network.
#pragma once

Const NET_IDLE = 0          ' never connected
Const NET_CONNECTING = 1    ' TCP, TLS and WebSocket handshake in progress
Const NET_OPEN = 2          ' messages can be exchanged
Const NET_CLOSED = 3        ' closed normally (by us or the server; see Net_CloseCode)
Const NET_FAILED = 4        ' could not connect, or the connection broke (see Net_Error)

Const NET_MAX_MESSAGE = 1048576          ' largest message accepted from the server
Const NET_IN_QUEUE = 512                 ' messages waiting for the program
Const NET_OUT_QUEUE = 128                ' messages waiting to be sent

' Loads the network library once. False if it is missing or too old (Net_LibraryError = key).
Declare Function Net_Init() As Boolean
Declare Function Net_LibraryError() As String     ' translation key ("" when the library works)
Declare Function Net_LibraryInfo() As String      ' library name/version, for the log

' Splits and checks a server address: wss://, or ws:// to localhost. errKey = translation key.
Declare Function Net_ParseUrl(ByRef url As Const String, ByRef secure As Boolean, ByRef host As String, _
                              ByRef port As Long, ByRef path As String, ByRef errKey As String) As Boolean

' Starts connecting (returns at once). False if the address is invalid or the library is missing.
Declare Function Net_Connect(ByRef url As Const String, ByRef errKey As String) As Boolean
Declare Function Net_State() As Long
Declare Function Net_Error() As String           ' translation key for NET_FAILED
Declare Function Net_ErrorDetail() As String     ' technical detail for the log
Declare Function Net_CloseCode() As Long         ' WebSocket close code from the server (0 = none)

' Queues one text message. False if not connected or the queue is full.
Declare Function Net_Send(ByRef text As Const String) As Boolean
' Takes the next received message. False if none is waiting.
Declare Function Net_Receive(ByRef text As String) As Boolean

' Closes the connection (sends a WebSocket close, stops the worker).
Declare Sub Net_Disconnect()
' At program end.
Declare Sub Net_Shutdown()
