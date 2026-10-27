' i18n.bi - translations loaded from data/lang/<code>.txt ("key = value" lines, UTF-8)
#pragma once

Const LANG_EN = 0
Const LANG_HE = 1
Const LANG_COUNT = 2

Declare Function I18n_Load(ByRef langDir As String) As Boolean
Declare Sub I18n_SetLang(ByVal lang As Long)
Declare Function I18n_Lang() As Long
Declare Function I18n_Code(ByVal lang As Long) As String
Declare Function I18n_FromCode(ByRef code As String) As Long
Declare Function I18n_IsRTL() As Boolean
Declare Function Tr(ByRef key As String) As String
Declare Function TrL(ByRef key As String, ByVal lang As Long) As String
Declare Function TrF(ByRef key As String, ByRef a1 As String, ByRef a2 As String = "", ByRef a3 As String = "") As String
Declare Function I18n_Has(ByRef key As String, ByVal lang As Long) As Boolean
Declare Function I18n_KeyCount(ByVal lang As Long) As Long
Declare Function I18n_KeyAt(ByVal lang As Long, ByVal i As Long) As String
Declare Function Str_Unescape(ByRef s As String) As String
