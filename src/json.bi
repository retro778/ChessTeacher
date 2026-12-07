' json.bi - small JSON reader, writer and string escaping (GUI-free), for the optional AI providers
' and online play.
' The parser builds a flat node table; strings are decoded to UTF-8 (\uXXXX incl. surrogate pairs).
#pragma once

Const JT_NULL = 0
Const JT_BOOL = 1
Const JT_NUM = 2
Const JT_STR = 3
Const JT_ARR = 4
Const JT_OBJ = 5

Type JsonNode
    kind As Long
    key As String          ' member name inside an object
    sval As String         ' string value, number text, "true"/"false"
    parent As Long
    firstChild As Long
    nextSibling As Long
    childCount As Long
End Type

Type JsonDoc
    nodes(Any) As JsonNode
    count As Long
    err As String
End Type

Declare Function Json_Parse(ByRef text As String, ByRef d As JsonDoc) As Boolean
Declare Function Json_Get(ByRef d As JsonDoc, ByVal node As Long, ByRef key As String) As Long
Declare Function Json_At(ByRef d As JsonDoc, ByVal node As Long, ByVal idx As Long) As Long
Declare Function Json_Str(ByRef d As JsonDoc, ByVal node As Long) As String
Declare Function Json_Path(ByRef d As JsonDoc, ByRef path As String) As Long
Declare Function Json_Escape(ByRef s As String) As String

' convenience accessors (obj = object node; missing members give the default)
Declare Function Json_Kind(ByRef d As JsonDoc, ByVal node As Long) As Long      ' -1 if no such node
Declare Function Json_Count(ByRef d As JsonDoc, ByVal node As Long) As Long     ' children of an array/object
Declare Function Json_Has(ByRef d As JsonDoc, ByVal obj As Long, ByRef key As String) As Boolean   ' present and not null
Declare Function Json_IsNull(ByRef d As JsonDoc, ByVal obj As Long, ByRef key As String) As Boolean  ' missing or null
Declare Function Json_GetStr(ByRef d As JsonDoc, ByVal obj As Long, ByRef key As String, ByRef def As String = "") As String
Declare Function Json_GetInt(ByRef d As JsonDoc, ByVal obj As Long, ByRef key As String, ByVal def As LongInt = 0) As LongInt
Declare Function Json_GetBool(ByRef d As JsonDoc, ByVal obj As Long, ByRef key As String, ByVal def As Boolean = False) As Boolean

' writer for one flat-ish object: JW_Begin, members, JW_End for nested objects, JW_Text
Type JsonWriter
    buf As String
    depth As Long
    first(0 To 15) As Long
End Type
Declare Sub JW_Begin(ByRef w As JsonWriter)
Declare Sub JW_Str(ByRef w As JsonWriter, ByRef key As String, ByRef value As String)
Declare Sub JW_Int(ByRef w As JsonWriter, ByRef key As String, ByVal value As LongInt)
Declare Sub JW_Bool(ByRef w As JsonWriter, ByRef key As String, ByVal value As Boolean)
Declare Sub JW_BeginObj(ByRef w As JsonWriter, ByRef key As String)
Declare Sub JW_End(ByRef w As JsonWriter)
Declare Function JW_Text(ByRef w As JsonWriter) As String     ' closes all open objects
