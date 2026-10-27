' boardview.bi - interactive chessboard widget (drawing, mouse/keyboard input,
' promotion picker, highlights, teaching arrows, move animation) and piece sets.
#pragma once
#include once "rules.bi"
#include once "gfx.bi"

Const BV_MAXARROWS = 16
Const BV_MAXMARKS = 64

Type BoardView
    x As Long
    y As Long
    size As Long
    flipped As Long
    interactive As Long
    sideMask As Long           ' 1 = white may move, 2 = black, 3 = both
    sel As Long
    pressSq As Long
    pressX As Long
    pressY As Long
    dragging As Long
    promoPending As Long
    promoFrom As Long
    promoTo As Long
    lastFrom As Long
    lastTo As Long
    kbSq As Long               ' keyboard cursor square
    kbActive As Long
    arrowN As Long
    arrFrom(0 To BV_MAXARROWS - 1) As Long
    arrTo(0 To BV_MAXARROWS - 1) As Long
    arrCol(0 To BV_MAXARROWS - 1) As ULong
    markN As Long
    markSq(0 To BV_MAXMARKS - 1) As Long
    markCol(0 To BV_MAXMARKS - 1) As ULong
    markKind(0 To BV_MAXMARKS - 1) As Long   ' 0 = fill, 1 = ring, 2 = dot
    animFrom As Long
    animTo As Long
    animPiece As Long
    animStart As Double
    animDur As Double
    showLegal As Long
    showLast As Long
    showCoords As Long
    showArrows As Long
    labelSquares As Long       ' print square names on every square (coordinates lesson)
    busy As Long               ' input disabled (e.g. computer thinking)
    autoQueen As Long
    editMode As Long           ' position editor: no move generation or check display
End Type

Declare Sub Bv_Init(ByRef bv As BoardView)
Declare Sub Bv_ClearMarks(ByRef bv As BoardView)
Declare Sub Bv_AddArrow(ByRef bv As BoardView, ByVal from As Long, ByVal dest As Long, ByVal col As ULong)
Declare Sub Bv_AddMark(ByRef bv As BoardView, ByVal sq As Long, ByVal col As ULong, ByVal kind As Long = 0)
Declare Sub Bv_SetLastMove(ByRef bv As BoardView, ByVal from As Long, ByVal dest As Long)
Declare Sub Bv_Animate(ByRef bv As BoardView, ByRef m As ChMove, ByVal now As Double)
Declare Function Bv_Animating(ByRef bv As BoardView, ByVal now As Double) As Boolean
Declare Function Bv_Frame(ByRef bv As BoardView, ByRef p As ChPos, ByRef outMove As ChMove, ByVal now As Double) As Boolean
Declare Function Bv_SquareAt(ByRef bv As BoardView, ByVal mx As Long, ByVal my As Long) As Long
Declare Sub Bv_SquareXY(ByRef bv As BoardView, ByVal sq As Long, ByRef sx As Long, ByRef sy As Long)
Declare Function Bv_ClickedSquare(ByRef bv As BoardView) As Long
Declare Sub Piece_Draw(ByRef cv As Canvas, ByVal pc As Long, ByVal x As Long, ByVal y As Long, ByVal size As Long, ByVal alpha As Long = 255)
Declare Sub Pieces_SetSet(ByVal setIdx As Long)
Declare Function Pieces_SetName(ByVal setIdx As Long) As String
