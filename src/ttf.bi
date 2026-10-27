' ttf.bi - minimal TrueType (glyf outline) font reader and glyph rasterizer
#pragma once

Type TtfFont
    dat As UByte Ptr
    size As Long
    numGlyphs As Long
    unitsPerEm As Long
    locFmt As Long
    ascender As Long
    descender As Long
    lineGap As Long
    numHMetrics As Long
    oCmap As Long          ' offset of the chosen cmap subtable
    cmapFmt As Long
    oLoca As Long
    oGlyf As Long
    oHmtx As Long
    valid As Long
    fileName As String
End Type

Type GlyphBitmap
    w As Long
    h As Long
    left As Long           ' pixel offset from pen x to bitmap left
    top As Long            ' pixel offset from baseline to bitmap top (negative = above)
    advance As Single      ' pen advance in pixels
    mask As UByte Ptr
End Type

Declare Function Ttf_Load(ByRef f As TtfFont, ByRef path As String) As Boolean
Declare Sub Ttf_Free(ByRef f As TtfFont)
Declare Function Ttf_GlyphIndex(ByRef f As TtfFont, ByVal cp As Long) As Long
Declare Function Ttf_AdvanceUnits(ByRef f As TtfFont, ByVal gi As Long) As Long
Declare Function Ttf_Render(ByRef f As TtfFont, ByVal gi As Long, ByVal px As Single, ByRef gb As GlyphBitmap) As Boolean
Declare Function Ttf_GlyphBox(ByRef f As TtfFont, ByVal gi As Long, ByRef x0 As Long, ByRef y0 As Long, ByRef x1 As Long, ByRef y1 As Long) As Boolean
