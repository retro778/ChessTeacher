' famous.bi - curated famous games (data/games/*.txt, format docs/GAMES_FORMAT.md). GUI-free.
' Moves are parsed and checked by the rules module; texts exist in English and Hebrew.
#pragma once
#include once "game.bi"

Type FamousGame
    id As String
    title(0 To 1) As String
    white As String
    black As String
    event(0 To 1) As String
    date As String
    result As String
    school As String          ' romantic | classical | hypermodern | modern
    opening(0 To 1) As String
    source As String
    checked As String         ' date the score was checked against the source
    srcnote(0 To 1) As String
    intro(0 To 1) As String
    moves As String
    ' per-move items, keyed by labels like "12w" / "12b" (the move about to be played or just played)
    noteLbl(Any) As String
    noteTxt(Any) As String    ' 2 per label: en, he
    noteN As Long
    guessLbl(Any) As String
    guessHint(Any) As String  ' 2 per label
    guessN As Long
    qLbl(Any) As String
    qText(Any) As String      ' 2 per question
    qOpts(Any) As String      ' 2 per question: "A | B | C"
    qExplain(Any) As String   ' 2 per question
    qAnswer(Any) As Long
    qN As Long
    fileName As String
End Type

Declare Function Famous_Load(ByRef dirPath As String, ByRef errMsg As String) As Boolean
Declare Function Famous_Count() As Long
Declare Function Famous_Get(ByVal i As Long) As FamousGame Ptr
Declare Function Famous_Find(ByRef id As String) As Long
Declare Function Famous_BuildGame(ByVal i As Long, ByRef g As ChGame) As Boolean
Declare Function Famous_Label(ByRef g As ChGame, ByVal node As Long) As String
Declare Function Famous_Note(ByVal i As Long, ByRef lbl As String, ByVal lang As Long) As String
Declare Function Famous_GuessIdx(ByVal i As Long, ByRef lbl As String) As Long
Declare Function Famous_QuestionIdx(ByVal i As Long, ByRef lbl As String) As Long
Declare Function Famous_Validate(errs() As String) As Long
Declare Function Famous_Text(t() As String, ByVal idx As Long, ByVal lang As Long) As String
