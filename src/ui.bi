' ui.bi - immediate-mode widgets with scaling, keyboard focus, tooltips,
' scrolling, dialogs and right-to-left mirroring.
#pragma once
#include once "gfx.bi"
#include once "text.bi"
#include once "platform.bi"

Type URect
    x As Long
    y As Long
    w As Long
    h As Long
End Type

Const FS_SMALL = 0
Const FS_BODY = 1
Const FS_LARGE = 2
Const FS_TITLE = 3
Const FS_HUGE = 4

Const BTN_NORMAL = 0
Const BTN_PRIMARY = 1
Const BTN_DANGER = 2
Const BTN_FLAT = 3
Const BTN_SELECTED = 4

Const TOAST_INFO = 0
Const TOAST_GOOD = 1
Const TOAST_BAD = 2

Type UiState
    cv As Canvas Ptr
    ist As InputState Ptr
    w As Long
    h As Long
    scale As Single
    textScale As Single
    rtl As Long
    now As Double
    frame As Long
    hot As String
    active As String
    focus As String
    blocked As Long
    ' input clip (scroll areas)
    ix0 As Long
    iy0 As Long
    ix1 As Long
    iy1 As Long
    ' tooltip
    tipId As String
    tipText As String
    tipStart As Double
    tipX As Long
    tipY As Long
    ' toast
    toastMsg As String
    toastKind As Long
    toastUntil As Double
    cursor As Long
    textFocus As Long
    caret As Long
    anim As Long            ' a widget asked for continuous redraw
    mouseUsed As Long       ' a widget consumed the mouse press this frame
End Type

Extern gUi As UiState

Declare Sub Ui_Init()
Declare Sub Ui_BeginFrame(ByRef cv As Canvas, ByRef ist As InputState, ByVal now As Double, ByVal scalePct As Long, ByVal textPct As Long, ByVal rtl As Long)
Declare Sub Ui_EndFrame()
Declare Function Ui_S(ByVal v As Single) As Long
Declare Function Ui_FS(ByVal kind As Long) As Long
Declare Function Ui_MirX(ByVal x As Long, ByVal w As Long, ByVal cx As Long, ByVal cw As Long) As Long
Declare Sub Ui_Block(ByVal b As Long)
Declare Function Ui_Hover(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long) As Boolean
Declare Function Ui_ClickIn(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long) As Boolean
Declare Function Ui_KeyPressed(ByVal k As Long, ByVal mods As Long = 0) As Boolean
Declare Function Ui_AnyKey() As Boolean
Declare Sub Ui_Focusable(ByRef id As String)
Declare Sub Ui_SetFocus(ByRef id As String)
Declare Function Ui_Button(ByRef id As String, ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByRef label As String, ByVal kind As Long = BTN_NORMAL, ByVal enabled As Long = 1, ByRef tip As String = "") As Boolean
Declare Function Ui_Check(ByRef id As String, ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByRef label As String, ByRef v As Long, ByRef tip As String = "") As Boolean
Declare Function Ui_Choice(ByRef id As String, ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByRef label As String, ByRef opts As String, ByRef idx As Long, ByRef tip As String = "") As Boolean
Declare Function Ui_Slider(ByRef id As String, ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByRef label As String, ByRef v As Long, ByVal lo As Long, ByVal hi As Long, ByRef tip As String = "", ByRef suffix As String = "") As Boolean
Declare Function Ui_TextField(ByRef id As String, ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByRef txt As String, ByRef hint As String = "", ByVal secret As Long = 0, ByVal maxLen As Long = 300) As Long
Declare Sub Ui_Label(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByRef txt As String, ByVal fs As Long, ByVal col As ULong, ByVal align As Long = ALIGN_START, ByVal face As Long = FACE_REGULAR)
Declare Sub Ui_Panel(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByVal alt As Long = 0)
Declare Function Ui_TextBlock(ByVal x As Long, ByVal y As Long, ByVal w As Long, ByRef txt As String, ByVal fs As Long, ByVal col As ULong, ByVal align As Long = ALIGN_START, ByVal face As Long = FACE_REGULAR) As Long
Declare Function Ui_TextHeight(ByRef txt As String, ByVal fs As Long, ByVal w As Long, ByVal face As Long = FACE_REGULAR) As Long
Declare Function Ui_ScrollBegin(ByRef id As String, ByVal x As Long, ByVal y As Long, ByVal w As Long, ByVal h As Long, ByVal contentH As Long) As Long
Declare Sub Ui_ScrollEnd()
Declare Sub Ui_ScrollTo(ByRef id As String, ByVal offset As Long)
Declare Function Ui_ScrollGet(ByRef id As String) As Long
Declare Sub Ui_Toast(ByRef msg As String, ByVal kind As Long = TOAST_INFO)
Declare Sub Ui_Tip(ByRef id As String, ByRef tip As String)
Declare Function Ui_DialogBegin(ByVal w As Long, ByVal h As Long, ByRef title As String) As URect
Declare Sub Ui_Badge(ByVal x As Long, ByVal y As Long, ByVal h As Long, ByRef txt As String, ByVal bg As ULong, ByVal fg As ULong, ByVal alignEnd As Long = 0)
Declare Function Ui_BadgeWidth(ByRef txt As String, ByVal h As Long) As Long
