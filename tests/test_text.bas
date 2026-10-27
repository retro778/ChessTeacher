' test_text.bas - text rendering: every translated string has glyphs in the bundled
' fonts; wrapping respects the width; right-to-left alignment really ends on the right.
#include once "../src/text.bi"
#include once "../src/bidi.bi"
#include once "../src/i18n.bi"
#include once "../src/storage.bi"
#include once "testutil.bi"

Dim As String root = ExePath() & "/.."
Check(Txt_Init(root & "/fonts"), "fonts load")
Check(I18n_Load(root & "/data/lang"), "translations load")

' 1. no missing glyphs in any UI string (both languages)
Dim As Canvas cv
Cv_Create(cv, 900, 900)
Dim As Long before = Txt_MissingGlyphs()
For L As Long = 0 To LANG_COUNT - 1
    For i As Long = 0 To I18n_KeyCount(L) - 1
        Dim As String v = TrL(I18n_KeyAt(L, i), L)
        Txt_Width(v, FACE_REGULAR, 16)
        Txt_Width(v, FACE_BOLD, 16)
    Next
Next
' chess figurines and symbols used by the interface
Dim As String sym
For cp As Long = &h2654 To &h265F: sym &= Utf8_Encode(cp): Next
sym &= Utf8_Encode(&h2026) & Utf8_Encode(&h2014) & Utf8_Encode(&h25CF) & Utf8_Encode(&h2714) & Utf8_Encode(&h2716) & Utf8_Encode(&h2022)
Txt_Width(sym, FACE_REGULAR, 16)
Txt_Width(sym, FACE_MONO, 16)
Check(Txt_MissingGlyphs() - before = 0, "all interface characters exist in the fonts (" & (Txt_MissingGlyphs() - before) & " missing)")

' 2. wrapping keeps every line inside the width (long help texts, both languages, several sizes)
Dim As Long tooWide = 0, checkedLines = 0
Dim As Long sizes(0 To 2) = {13, 16, 24}
Dim As Long widths(0 To 2) = {220, 480, 900}
For L As Long = 0 To LANG_COUNT - 1
    For s As Long = 1 To 14
        Dim As String txt = TrL("help.s" & s & ".body", L)
        For k As Long = 0 To 2
            Dim As TxtBlock b
            Blk_Build(b, txt, FACE_REGULAR, sizes(k), widths(k), IIf(L = LANG_HE, 1, 0))
            For ln As Long = 0 To b.lines - 1
                ' measure the line without trailing spaces
                Dim As String part
                For q As Long = b.lineStart(ln) To b.lineStart(ln) + b.lineLen(ln) - 1
                    part &= Utf8_Encode(b.cps(q))
                Next
                part = RTrim(part)
                Dim As Long w = Txt_Width(part, FACE_REGULAR, sizes(k))
                checkedLines += 1
                ' a single word longer than the line may overflow; real text words are short
                If w > widths(k) + 2 AndAlso InStr(part, " ") > 0 Then tooWide += 1
            Next
        Next
    Next
Next
Check(tooWide = 0, "wrapped lines fit their width (" & tooWide & " of " & checkedLines & " too wide)")

' 3. RTL block aligns to the right edge, LTR block to the left edge
Function InkBounds(ByRef c As Canvas, ByRef x0 As Long, ByRef x1 As Long) As Boolean
    x0 = c.w: x1 = -1
    For y As Long = 0 To c.h - 1
        For x As Long = 0 To c.w - 1
            If (c.px[y * c.w + x] And &hFF) < 128 Then
                If x < x0 Then x0 = x
                If x > x1 Then x1 = x
            End If
        Next
    Next
    Return x1 >= 0
End Function
Dim As Canvas c2
Cv_Create(c2, 400, 60)
Cv_Clear(c2, &hFFFFFFFF)
Dim As TxtBlock bh
Blk_Build(bh, TrL("side.white", LANG_HE), FACE_REGULAR, 20, 380, 1)
Blk_Draw(c2, bh, 10, 10, &hFF000000, ALIGN_START)
Dim As Long x0, x1
Check(InkBounds(c2, x0, x1) AndAlso x1 > 370 AndAlso x0 > 200, "Hebrew text is right-aligned (ink " & x0 & ".." & x1 & ")")
Cv_Clear(c2, &hFFFFFFFF)
Blk_Build(bh, "White", FACE_REGULAR, 20, 380, 0)
Blk_Draw(c2, bh, 10, 10, &hFF000000, ALIGN_START)
Check(InkBounds(c2, x0, x1) AndAlso x0 < 20 AndAlso x1 < 150, "English text is left-aligned (ink " & x0 & ".." & x1 & ")")

' 4. visual order of a Hebrew sentence with notation: the move is drawn as one left-to-right unit
Dim As String s1 = TrL("side.white", LANG_HE) & " " & Bidi_Iso("Nf3") & " " & TrL("side.black", LANG_HE)
Dim As String vis = Bidi_VisualString(s1, 1)
Check(InStr(vis, "Nf3") > 0, "notation keeps its order inside Hebrew: " & vis)

' 5. ellipsis fitting
Dim As String fitted = Txt_Fit(TrL("help.s1.body", LANG_HE), FACE_REGULAR, 16, 200)
Check(Txt_Width(fitted, FACE_REGULAR, 16) <= 200, "Txt_Fit result fits")

Txt_Shutdown()
End Test_Finish("test_text")
