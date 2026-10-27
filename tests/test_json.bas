' test_json.bas - JSON reader and escaping
#include once "../src/json.bi"
#include once "testutil.bi"

Dim As JsonDoc d
Check(Json_Parse("{""a"": 1, ""b"": [true, false, null, ""x""], ""c"": {""d"": ""e""}}", d), "parse object")
CheckEq(Json_Str(d, Json_Path(d, "c.d")), "e", "nested path")
CheckEq(Json_Str(d, Json_Path(d, "b.3")), "x", "array index")
CheckEq(Json_Str(d, Json_Path(d, "a")), "1", "number text")
Check(d.nodes(Json_Path(d, "b.2")).kind = JT_NULL AndAlso d.nodes(Json_Path(d, "b.0")).kind = JT_BOOL, "null and bool")
Check(Json_Path(d, "c.zz") = -1 AndAlso Json_Path(d, "b.9") = -1, "missing members")
' escapes and unicode (Hebrew, emoji via surrogate pair)
Check(Json_Parse("{""t"": ""line\nnext \""q\"" שח 😀 \\ \/""}", d), "parse escapes")
CheckEq(Json_Str(d, Json_Path(d, "t")), "line" & Chr(10) & "next ""q"" " & Chr(&hD7, &hA9, &hD7, &h97) & " " & Chr(&hF0, &h9F, &h98, &h80) & " \ /", "decoded string")
' raw UTF-8 passes through
Check(Json_Parse("[""שלום""]", d) AndAlso Json_Str(d, Json_Path(d, "0")) = "שלום", "raw UTF-8")
' realistic provider shapes
Dim As String anth = "{""id"":""msg_1"",""type"":""message"",""role"":""assistant"",""content"":[{""type"":""thinking"",""thinking"":"""",""signature"":""x""},{""type"":""text"",""text"":""Develop the knight.""}],""stop_reason"":""end_turn"",""usage"":{""input_tokens"":10,""output_tokens"":5}}"
Check(Json_Parse(anth, d), "anthropic-like response")
CheckEq(Json_Str(d, Json_Path(d, "content.1.text")), "Develop the knight.", "text block")
CheckEq(Json_Str(d, Json_Path(d, "stop_reason")), "end_turn", "stop reason")
' errors
Check(Not Json_Parse("{""a"": }", d), "missing value rejected")
Check(Not Json_Parse("{""a"": 1} x", d), "trailing text rejected")
Check(Not Json_Parse("""unterminated", d), "unterminated string rejected")
Check(Not Json_Parse("[1,", d), "unterminated array rejected")
Dim As String deep = String(100, "[") & String(100, "]")
Check(Not Json_Parse(deep, d), "too deep rejected")
' escaping round trip
Dim As String s = "He said ""hi""" & Chr(10) & Chr(9) & "\ end " & Chr(1) & " שח"
Check(Json_Parse("{""v"":" & Json_Escape(s) & "}", d) AndAlso Json_Str(d, Json_Path(d, "v")) = s, "escape round trip")
CheckEq(Json_Escape("a" & Chr(1)), """a\u0001""", "control char escape")
End Test_Finish("test_json")
