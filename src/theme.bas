' theme.bas - colour definitions
#include once "theme.bi"
#include once "gfx.bi"

Dim Shared gTheme As ThemeColors
Dim Shared gBoardPal As BoardPalette

Private Function H(ByVal v As ULong) As ULong
    Return v Or &hFF000000
End Function

Sub Theme_GetPalette(ByVal i As Long, ByRef p As BoardPalette)
    Select Case i
    Case 1   ' tournament green
        p.nameKey = "pal.green"
        p.light = H(&hEEEED2): p.dark = H(&h769656): p.frame = H(&h4B5E3A)
    Case 2   ' blue
        p.nameKey = "pal.blue"
        p.light = H(&hDEE3E6): p.dark = H(&h8CA2AD): p.frame = H(&h4F6470)
    Case 3   ' marble grey
        p.nameKey = "pal.marble"
        p.light = H(&hE6E2DA): p.dark = H(&hA19C93): p.frame = H(&h5E5A54)
    Case 4   ' high contrast
        p.nameKey = "pal.contrast"
        p.light = H(&hFFFFFF): p.dark = H(&h6E7F8C): p.frame = H(&h1E2A33)
    Case 5   ' romantic rosewood
        p.nameKey = "pal.rosewood"
        p.light = H(&hF2DEC4): p.dark = H(&hA0574B): p.frame = H(&h5A2A25)
    Case Else ' walnut (classical)
        p.nameKey = "pal.walnut"
        p.light = H(&hF0D9B5): p.dark = H(&hB58863): p.frame = H(&h6B4A2F)
    End Select
    p.coordLight = Col_Mix(p.dark, &hFF000000, 0.15)
    p.coordDark = Col_Mix(p.light, &hFFFFFFFF, 0.2)
    p.lastMove = &h70D8C23A
    p.selected = &h8C4C9AD9
    p.legalDot = &h66202020
    p.check = &hC8E0403A
    p.hint = &hA0E39B2B
    If i = 4 Then
        p.lastMove = &h90FFD000
        p.legalDot = &h99000000
    End If
End Sub

Function Theme_PaletteName(ByVal i As Long) As String
    Dim As BoardPalette p
    Theme_GetPalette(i, p)
    Return p.nameKey
End Function

Sub Theme_Apply(ByVal style As Long, ByVal dark As Long, ByVal palIdx As Long)
    Theme_GetPalette(palIdx, gBoardPal)
    With gTheme
        Select Case style
        Case STYLE_ROMANTIC
            If dark Then
                .bgTop = H(&h2A1A1E): .bgBottom = H(&h1A1013)
                .panel = H(&h36242A): .panelAlt = H(&h402C33): .border = H(&h5E3F48)
                .text = H(&hF1E6DC): .textDim = H(&hBFA9A0)
                .accent = H(&hD4A24C): .accentText = H(&h241612)
                .button = H(&h4A3038): .buttonHover = H(&h5C3B45): .buttonText = H(&hF1E6DC)
                .notation = H(&hF0C674): .titleText = H(&hE8C27A)
            Else
                .bgTop = H(&hF6EBDD): .bgBottom = H(&hE9D6C0)
                .panel = H(&hFFF8EE): .panelAlt = H(&hF6EADB): .border = H(&hD3B9A0)
                .text = H(&h3A2025): .textDim = H(&h7A5A5C)
                .accent = H(&h8E2E3B): .accentText = H(&hFFF5EC)
                .button = H(&hF0DFCB): .buttonHover = H(&hE7CDB2): .buttonText = H(&h3A2025)
                .notation = H(&h8E2E3B): .titleText = H(&h6E1F2B)
            End If
        Case STYLE_MODERN
            If dark Then
                .bgTop = H(&h1A2026): .bgBottom = H(&h12161A)
                .panel = H(&h222A31): .panelAlt = H(&h29323A): .border = H(&h3A4650)
                .text = H(&hE6EDF2): .textDim = H(&h9AAAB6)
                .accent = H(&h3FB6A8): .accentText = H(&h0C1A18)
                .button = H(&h2E3943): .buttonHover = H(&h394652): .buttonText = H(&hE6EDF2)
                .notation = H(&h6FD3C6): .titleText = H(&hBFEDE6)
            Else
                .bgTop = H(&hEEF2F5): .bgBottom = H(&hDDE5EA)
                .panel = H(&hFFFFFF): .panelAlt = H(&hF3F6F8): .border = H(&hC9D3DA)
                .text = H(&h1D2830): .textDim = H(&h5D6C77)
                .accent = H(&h147A70): .accentText = H(&hFFFFFF)
                .button = H(&hE4EAEE): .buttonHover = H(&hD3DDE3): .buttonText = H(&h1D2830)
                .notation = H(&h0F6B62): .titleText = H(&h0F4F48)
            End If
        Case Else ' classical
            If dark Then
                .bgTop = H(&h26221D): .bgBottom = H(&h181512)
                .panel = H(&h312B25): .panelAlt = H(&h3A332C): .border = H(&h584C3F)
                .text = H(&hEFE7DB): .textDim = H(&hB4A794)
                .accent = H(&hC9A063): .accentText = H(&h211A12)
                .button = H(&h433A31): .buttonHover = H(&h54483C): .buttonText = H(&hEFE7DB)
                .notation = H(&hE2BF84): .titleText = H(&hE6CFA6)
            Else
                .bgTop = H(&hF5EFE4): .bgBottom = H(&hE6DAC6)
                .panel = H(&hFFFCF6): .panelAlt = H(&hF5EEE2): .border = H(&hD5C6AE)
                .text = H(&h2B241C): .textDim = H(&h6E6252)
                .accent = H(&h7A5130): .accentText = H(&hFFF8EE)
                .button = H(&hEEE3D1): .buttonHover = H(&hE3D3BA): .buttonText = H(&h2B241C)
                .notation = H(&h7A4A1E): .titleText = H(&h5A3A1E)
            End If
        End Select
        If dark Then
            .danger = H(&hE0605A): .good = H(&h6CC070): .warn = H(&hE6B34A)
            .focus = H(&h7FB4FF): .shadow = &h60000000: .inputBg = Col_Mix(.panel, &hFF000000, 0.25)
            .selection = &h604C9AD9
        Else
            .danger = H(&hB3362F): .good = H(&h2E7D32): .warn = H(&h9A6A00)
            .focus = H(&h1F6FD1): .shadow = &h30000000: .inputBg = H(&hFFFFFF)
            .selection = &h404C9AD9
        End If
    End With
End Sub
