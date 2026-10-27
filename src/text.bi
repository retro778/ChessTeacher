' text.bi - Unicode text rendering: font fallback chains, glyph cache,
' bidirectional single-line and wrapped-paragraph layout.
'
' Inline markup understood by paragraphs (and by Txt_Draw):
'   `...`   chess notation / technical text: left-to-right isolate, accent colour
'   **...** bold
#pragma once
#include once "gfx.bi"
#include once "ttf.bi"

Const FACE_REGULAR = 0
Const FACE_BOLD = 1
Const FACE_MONO = 2
Const FACE_COUNT = 3

Const ALIGN_START = 0     ' left in LTR, right in RTL
Const ALIGN_CENTER = 1
Const ALIGN_END = 2
Const ALIGN_LEFT = 3      ' always left
Const ALIGN_RIGHT = 4     ' always right

Const STY_ACCENT = 1
Const STY_BOLD = 2

Declare Function Txt_Init(ByRef fontDir As String) As Boolean
Declare Sub Txt_Shutdown()
Declare Function Txt_LineHeight(ByVal face As Long, ByVal size As Long) As Long
Declare Function Txt_Ascent(ByVal face As Long, ByVal size As Long) As Long
Declare Function Txt_Width(ByRef s As String, ByVal face As Long, ByVal size As Long) As Long
Declare Sub Txt_Draw(ByRef cv As Canvas, ByVal x As Long, ByVal y As Long, ByRef s As String, ByVal face As Long, ByVal size As Long, ByVal col As ULong, ByVal rtl As Long)
Declare Sub Txt_DrawBox(ByRef cv As Canvas, ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByRef s As String, ByVal face As Long, ByVal size As Long, ByVal col As ULong, ByVal align As Long, ByVal rtl As Long)
' layout audit (screenshot mode): visible texts that had to be cut with an ellipsis
Declare Sub Txt_AuditEnable(ByVal on1 As Long)
Declare Sub Txt_AuditReset()
Declare Function Txt_AuditCount() As Long
Declare Function Txt_AuditItem(ByVal i As Long) As String
Declare Sub Txt_AuditAdd(ByRef s As String)
Declare Function Txt_Fit(ByRef s As String, ByVal face As Long, ByVal size As Long, ByVal maxW As Long) As String
Declare Sub Txt_SetAccent(ByVal col As ULong)
Declare Function Txt_GlyphFor(ByVal face As Long, ByVal cp As Long, ByRef fontIdx As Long) As Long
Declare Function Txt_GetGlyph(ByVal fontIdx As Long, ByVal gi As Long, ByVal size As Long) As GlyphBitmap Ptr
Declare Function Txt_FontByName(ByRef fileName As String) As Long
Declare Function Txt_Font(ByVal idx As Long) As TtfFont Ptr
Declare Function Txt_MissingGlyphs() As Long

' A wrapped, bidi-resolved paragraph block (possibly several paragraphs separated by \n)
Type TxtBlock
    cps(Any) As Long
    sty(Any) As Long
    lev(Any) As Long
    n As Long
    lineStart(Any) As Long
    lineLen(Any) As Long
    lineBase(Any) As Long      ' paragraph level of the paragraph the line belongs to
    lines As Long
    face As Long
    size As Long
    maxW As Long
    rtl As Long
    lineH As Long
    height As Long
    src As String
End Type

Declare Sub Blk_Build(ByRef b As TxtBlock, ByRef s As String, ByVal face As Long, ByVal size As Long, ByVal maxW As Long, ByVal rtl As Long)
Declare Sub Blk_Draw(ByRef cv As Canvas, ByRef b As TxtBlock, ByVal x As Long, ByVal y As Long, ByVal col As ULong, ByVal align As Long)
Declare Function Blk_Height(ByRef s As String, ByVal face As Long, ByVal size As Long, ByVal maxW As Long, ByVal rtl As Long) As Long
