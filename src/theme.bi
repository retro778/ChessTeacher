' theme.bi - interface colours (atmosphere x light/dark) and board palettes
#pragma once

Type ThemeColors
    bgTop As ULong
    bgBottom As ULong
    panel As ULong
    panelAlt As ULong
    border As ULong
    text As ULong
    textDim As ULong
    accent As ULong
    accentText As ULong
    button As ULong
    buttonHover As ULong
    buttonText As ULong
    danger As ULong
    good As ULong
    warn As ULong
    focus As ULong
    shadow As ULong
    inputBg As ULong
    selection As ULong
    notation As ULong
    titleText As ULong
End Type

Type BoardPalette
    nameKey As String
    light As ULong
    dark As ULong
    frame As ULong
    coordLight As ULong      ' coordinate text drawn on light squares
    coordDark As ULong
    lastMove As ULong        ' translucent overlay
    selected As ULong
    legalDot As ULong
    check As ULong
    hint As ULong
End Type

Const STYLE_CLASSICAL = 0
Const STYLE_ROMANTIC = 1
Const STYLE_MODERN = 2
Const BOARD_PALETTES = 6
Const PIECE_SETS = 4

Extern gTheme As ThemeColors
Extern gBoardPal As BoardPalette

Declare Sub Theme_Apply(ByVal style As Long, ByVal dark As Long, ByVal palIdx As Long)
Declare Function Theme_PaletteName(ByVal i As Long) As String
Declare Sub Theme_GetPalette(ByVal i As Long, ByRef p As BoardPalette)
