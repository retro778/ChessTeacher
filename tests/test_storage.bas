' test_storage.bas - atomic saving, corruption recovery, translations parity
#include once "../src/storage.bi"
#include once "../src/i18n.bi"
#include once "testutil.bi"

Dim As String tdir = Test_TempDir("storage")
App_InitPaths(tdir)
Dim As String p = Path_Join(tdir, "progress.dat")
File_Delete(p): File_Delete(p & ".bak"): File_Delete(p & ".tmp")

' write / read back
Check(Store_WriteChecked(p, "version 1" & !"\n" & "data"), "first checked write")
Dim As String c
Check(Store_ReadChecked(p, c) = 0 AndAlso c = "version 1" & !"\n" & "data", "read back")
Check(Store_WriteChecked(p, "version 2"), "second write")
Check(Store_ReadChecked(p, c) = 0 AndAlso c = "version 2", "newest version read")
Check(File_Exists(p & ".bak"), "previous version kept as .bak")
Check(Not File_Exists(p & ".tmp"), "no temporary file left behind")

' corrupt the primary file (simulates an interrupted or damaged write)
Dim As String raw
File_ReadAll(p, raw)
File_WriteAll(p, Left(raw, Len(raw) - 3))
Check(Store_ReadChecked(p, c) = 1 AndAlso c = "version 1" & !"\n" & "data", "truncated file: backup used")
File_WriteAll(p, "#CTSUM 00000000 9" & !"\n" & "version 2")
Check(Store_ReadChecked(p, c) = 1, "bad checksum: backup used")
File_Delete(p)
Check(Store_ReadChecked(p, c) = 1, "missing primary: backup used")
File_Delete(p & ".bak")
Check(Store_ReadChecked(p, c) = -1 AndAlso c = "", "nothing usable reported")

' a stale .tmp from a crash must not disturb the next save
File_WriteAll(p & ".tmp", "garbage")
Check(Store_WriteChecked(p, "fresh"), "save over stale tmp")
Check(Store_ReadChecked(p, c) = 0 AndAlso c = "fresh", "fresh data read")

' CRC32 reference value ("123456789" -> CBF43926)
Check(Hex(Crc32_Of("123456789"), 8) = "CBF43926", "CRC32 check value")

' translations: both languages define the same keys, none empty
Check(I18n_Load(ExePath() & "/../data/lang"), "translation files load")
Dim As Long missing = 0
For L As Long = 0 To LANG_COUNT - 1
    Dim As Long other = 1 - L
    For i As Long = 0 To I18n_KeyCount(L) - 1
        Dim As String k = I18n_KeyAt(L, i)
        If Not I18n_Has(k, other) Then
            missing += 1
            Print "  key '" & k & "' missing in " & I18n_Code(other)
        End If
        If TrL(k, L) = "" Then Print "  empty value for " & k & " in " & I18n_Code(L): missing += 1
    Next
Next
Check(missing = 0, "English and Hebrew define the same keys (" & missing & " problems)")
Check(I18n_KeyCount(LANG_EN) > 200, "translation table size " & I18n_KeyCount(LANG_EN))
' placeholders must match between languages
Dim As Long phBad = 0
For i As Long = 0 To I18n_KeyCount(LANG_EN) - 1
    Dim As String k = I18n_KeyAt(LANG_EN, i)
    For n As Long = 1 To 3
        Dim As String tag = "{" & n & "}"
        If (InStr(TrL(k, LANG_EN), tag) > 0) <> (InStr(TrL(k, LANG_HE), tag) > 0) Then phBad += 1: Print "  placeholder " & tag & " differs in " & k
    Next
    ' backtick pairs must be balanced
    Dim As Long bt = 0
    Dim As String hv = TrL(k, LANG_HE)
    For q As Long = 0 To Len(hv) - 1
        If hv[q] = 96 Then bt += 1
    Next
    If bt Mod 2 Then phBad += 1: Print "  unbalanced backticks in he:" & k
Next
Check(phBad = 0, "placeholders and notation marks consistent")
I18n_SetLang(LANG_HE)
Check(TrF("play.sidetomove", Tr("side.white")) <> "", "Hebrew formatting works")
CheckEq(Tr("no.such.key"), "no.such.key", "missing key falls back to the key")

End Test_Finish("test_storage")
