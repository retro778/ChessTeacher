' json.bi - small JSON reader and string escaping (GUI-free), for the optional AI providers.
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
