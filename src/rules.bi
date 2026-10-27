' rules.bi - chess rules: board representation, legal move generation,
' FEN, move notation (UCI / SAN), check / mate / stalemate, dead positions.
' This module is the only authority on move legality in Chess Teacher.
#pragma once

Const PC_NONE = 0
Const PC_PAWN = 1
Const PC_KNIGHT = 2
Const PC_BISHOP = 3
Const PC_ROOK = 4
Const PC_QUEEN = 5
Const PC_KING = 6

Const CLR_WHITE = 0
Const CLR_BLACK = 1

' Piece code on a square: 0 = empty, white = type (1..6), black = type + 8.
#define PieceType(p) ((p) And 7)
#define PieceColor(p) (((p) Shr 3) And 1)
#define MakePiece(c, t) (((c) Shl 3) Or (t))
' Squares: a1 = 0, b1 = 1, ..., h8 = 63.
#define SqFile(s) ((s) And 7)
#define SqRank(s) ((s) Shr 3)
#define MakeSq(f, r) (((r) Shl 3) Or (f))

Const CASTLE_WK = 1
Const CASTLE_WQ = 2
Const CASTLE_BK = 4
Const CASTLE_BQ = 8

Const MF_CAPTURE = 1
Const MF_EP = 2
Const MF_CASTLE = 4
Const MF_DOUBLE = 8
Const MF_PROMO = 16

Type ChMove
    from As UByte
    dest As UByte
    promo As UByte     ' piece type (PC_KNIGHT..PC_QUEEN) or 0
    flags As UByte
    pc As UByte        ' moving piece code
    cap As UByte       ' captured piece code (0 if none)
End Type

Type ChMoveList
    count As Long
    m(0 To 255) As ChMove
End Type

Type ChPos
    sq(0 To 63) As UByte
    side As Long
    castle As Long
    ep As Long          ' en passant target square, -1 if none
    halfmove As Long
    fullmove As Long
    kingSq(0 To 1) As Long
End Type

' Position status (rules only; repetition and move-count draws live in game.bas)
Const ST_NORMAL = 0
Const ST_CHECKMATE = 1
Const ST_STALEMATE = 2
Const ST_DEAD = 3          ' insufficient material / dead position (detected cases only)

Declare Sub Ch_Init()
Declare Sub Pos_Clear(ByRef p As ChPos)
Declare Sub Pos_SetStart(ByRef p As ChPos)
Declare Function Pos_FromFEN(ByRef p As ChPos, ByRef fen As String, ByRef errKey As String) As Boolean
Declare Function Pos_ToFEN(ByRef p As ChPos) As String
Declare Function Pos_Validate(ByRef p As ChPos, ByRef errKey As String) As Boolean
Declare Function Pos_Attacked(ByRef p As ChPos, ByVal s As Long, ByVal byColor As Long) As Boolean
Declare Function Pos_InCheck(ByRef p As ChPos) As Boolean
Declare Sub Pos_GenPseudo(ByRef p As ChPos, ByRef ml As ChMoveList)
Declare Sub Pos_GenLegal(ByRef p As ChPos, ByRef ml As ChMoveList)
Declare Sub Pos_MakeMove(ByRef p As ChPos, ByRef m As ChMove)
Declare Function Pos_FindLegal(ByRef p As ChPos, ByVal from As Long, ByVal dest As Long, ByVal promo As Long, ByRef m As ChMove) As Boolean
Declare Function Pos_IsLegal(ByRef p As ChPos, ByRef m As ChMove) As Boolean
Declare Function Pos_Perft(ByRef p As ChPos, ByVal depth As Long) As LongInt
Declare Function Pos_Status(ByRef p As ChPos) As Long
Declare Function Pos_HasLegalMove(ByRef p As ChPos) As Boolean
Declare Function Pos_IsDeadPosition(ByRef p As ChPos) As Boolean
Declare Function Pos_CanEverMate(ByRef p As ChPos, ByVal clr As Long) As Boolean
Declare Function Pos_RepKey(ByRef p As ChPos) As ULongInt
Declare Function Pos_Material(ByRef p As ChPos, ByVal clr As Long) As Long

Declare Function Sq_Name(ByVal s As Long) As String
Declare Function Sq_Parse(ByRef s As String) As Long
Declare Function Mv_ToUCI(ByRef m As ChMove) As String
Declare Function Mv_FromUCI(ByRef p As ChPos, ByRef s As String, ByRef m As ChMove) As Boolean
Declare Function Mv_ToSAN(ByRef p As ChPos, ByRef m As ChMove) As String
Declare Function Mv_FromSAN(ByRef p As ChPos, ByRef s As String, ByRef m As ChMove) As Boolean
Declare Function Mv_Same(ByRef a As ChMove, ByRef b As ChMove) As Boolean
Declare Function Piece_Letter(ByVal t As Long) As String
Declare Function Piece_Value(ByVal t As Long) As Long
