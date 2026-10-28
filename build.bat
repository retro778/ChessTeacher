@echo off
rem Chess Teacher - native build on Windows (32-bit)
rem Requires: FreeBASIC win32 (fbc32.exe) and the SDL2 MinGW development package (i686 part).
rem   set FBC=C:\FreeBASIC\fbc32.exe
rem   set SDL2DIR=C:\SDL2-2.30.9\i686-w64-mingw32
rem Usage: build.bat          build program and tests
rem        build.bat test     build, then run the tests
cd /d "%~dp0"
if "%FBC%"=="" set FBC=fbc32
if "%SDL2DIR%"=="" set SDL2DIR=tools\SDL2-2.30.9\i686-w64-mingw32
set FLAGS=-w all -gen gcc -O 2 -mt
set CORE=src\rules.bas src\game.bas src\pgn.bas
set TEXT=src\gfx.bas src\ttf.bas src\bidi.bas src\text.bas
set ENG=src\proc.bas src\uci.bas src\opponent.bas
set LEARN=src\course.bas src\progress.bas src\tutor.bas src\history.bas src\planner.bas src\backup.bas src\analysis.bas src\famous.bas
set TOUR=src\tournament.bas src\rating.bas
set AIM=src\ai.bas src\http.bas src\json.bas src\keystore.bas src\ai_tutor.bas
set APP=src\platform.bas src\ui.bas src\boardview.bas src\i18n.bas src\storage.bas src\settings.bas src\theme.bas src\audio.bas

echo Building chessteacher.exe...
%FBC% %FLAGS% -s gui -p "%SDL2DIR%\lib" chessteacher.bas %CORE% %TEXT% %ENG% %LEARN% %TOUR% %AIM% %APP% res\chessteacher.rc -x chessteacher.exe
if errorlevel 1 goto failed
%FBC% %FLAGS% ctengine.bas src\rules.bas -x engines\ctengine.exe
if errorlevel 1 goto failed
copy /y "%SDL2DIR%\bin\SDL2.dll" . >nul
if exist lib\win32\bass.dll copy /y lib\win32\bass.dll . >nul

echo Building tests...
for %%t in (test_rules test_game test_bidi test_storage test_text) do (
    %FBC% %FLAGS% tests\%%t.bas %CORE% %TEXT% src\storage.bas src\i18n.bas -x tests\%%t.exe
    if errorlevel 1 goto failed
)
if not "%1"=="test" goto done
for %%t in (test_rules test_game test_bidi test_storage test_text) do (
    tests\%%t.exe
    if errorlevel 1 goto testfailed
)
:done
echo Done.
goto end
:testfailed
echo TESTS FAILED
exit /b 1
:failed
echo BUILD FAILED
exit /b 1
:end
