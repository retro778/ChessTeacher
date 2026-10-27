' pgn.bi - PGN import/export (tags, variations, comments, NAGs)
#pragma once
#include once "game.bi"

Declare Function Pgn_Split(ByRef text As String, chunks() As String) As Long
Declare Function Pgn_ParseOne(ByRef text As String, ByRef g As ChGame, ByRef errMsg As String) As Boolean
Declare Function Pgn_Export(ByRef g As ChGame) As String
Declare Function Nag_FromSymbol(ByRef s As String) As Long
Declare Function Nag_ToSymbol(ByVal n As Long) As String
