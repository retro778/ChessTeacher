#!/bin/sh
# Chess Teacher - build script for Linux x86_64 (native) and Windows x86 (cross-build under wine)
#
# Usage: ./build.sh            build the Linux program and tests
#        ./build.sh test       build, then run all tests
#        ./build.sh win32      cross-build chessteacher.exe with the Windows FreeBASIC under wine
#
# Requirements (Linux): FreeBASIC >= 1.10 (fbc), libsdl2-2.0-0 and the SDL2 development link
# (libsdl2-dev provides libSDL2.so). BASS is optional and loaded at run time.
set -e
cd "$(dirname "$0")"

FBC="${FBC:-fbc}"
FLAGS="-w all -gen gcc -O 2 -mt"
CORE="src/rules.bas src/game.bas src/pgn.bas"
TEXT="src/gfx.bas src/ttf.bas src/bidi.bas src/text.bas"
ENG="src/proc.bas src/uci.bas src/opponent.bas"
LEARN="src/course.bas src/progress.bas src/tutor.bas src/history.bas src/planner.bas src/backup.bas src/analysis.bas src/famous.bas"
TOUR="src/tournament.bas src/rating.bas"
AIM="src/ai.bas src/http.bas src/json.bas src/keystore.bas src/ai_tutor.bas"
NET="src/net.bas src/online.bas"
APP="src/platform.bas src/ui.bas src/boardview.bas src/i18n.bas src/storage.bas src/settings.bas src/theme.bas src/audio.bas"

if [ "$1" = "win32" ]; then
    # Cross-build: Windows FreeBASIC 1.10 (win32, includes gcc) run by wine.
    FBW="${FBW:-tools/FreeBASIC-1.10.1-winlibs-gcc-9.3.0/fbc32.exe}"
    SDLW="${SDLW:-tools/SDL2-2.30.9/i686-w64-mingw32}"
    W=build/win32
    mkdir -p $W/tests/data $W/engines
    wfbc() { WINEDEBUG=-all wine "$FBW" $FLAGS "$@"; }
    echo "Cross-building $W/chessteacher.exe (wine + fbc32)..."
    wfbc -s gui -p "$SDLW/lib" chessteacher.bas $CORE $TEXT $ENG $LEARN $TOUR $AIM $NET $APP res/chessteacher.rc -x $W/chessteacher.exe
    wfbc tests/test_course.bas $LEARN src/rules.bas src/game.bas src/pgn.bas src/i18n.bas src/storage.bas src/uci.bas src/proc.bas -x $W/tests/test_course.exe
    wfbc tests/test_tutor.bas src/tutor.bas src/rules.bas src/i18n.bas src/storage.bas -x $W/tests/test_tutor.exe
    wfbc tests/test_progress.bas src/progress.bas src/storage.bas -x $W/tests/test_progress.exe
    wfbc tests/test_planner.bas $LEARN src/rules.bas src/game.bas src/pgn.bas src/i18n.bas src/storage.bas src/uci.bas src/proc.bas -x $W/tests/test_planner.exe
    wfbc tests/test_backup.bas src/backup.bas src/storage.bas -x $W/tests/test_backup.exe
    wfbc tests/test_tournament.bas src/tournament.bas src/opponent.bas src/uci.bas src/proc.bas src/rules.bas src/storage.bas src/i18n.bas -x $W/tests/test_tournament.exe
    wfbc tests/test_rating.bas src/rating.bas src/history.bas src/progress.bas src/tournament.bas src/opponent.bas src/uci.bas src/proc.bas src/rules.bas src/storage.bas src/i18n.bas -x $W/tests/test_rating.exe
    wfbc tests/test_json.bas src/json.bas -x $W/tests/test_json.exe
    wfbc tests/test_ai.bas $AIM -x $W/tests/test_ai.exe
    wfbc tests/test_online.bas $NET src/json.bas -x $W/tests/test_online.exe
    wfbc tests/test_famous.bas src/famous.bas src/pgn.bas src/game.bas src/rules.bas src/storage.bas src/i18n.bas -x $W/tests/test_famous.exe
    wfbc tests/test_analysis.bas $LEARN src/rules.bas src/game.bas src/pgn.bas src/i18n.bas src/storage.bas src/uci.bas src/proc.bas -x $W/tests/test_analysis.exe
    wfbc ctengine.bas src/rules.bas -x $W/engines/ctengine.exe
    for t in test_rules test_game test_bidi test_storage test_text; do
        wfbc tests/$t.bas $CORE $TEXT src/storage.bas src/i18n.bas -x $W/tests/$t.exe
    done
    wfbc tests/fake_engine.bas src/rules.bas -x $W/tests/fake_engine.exe
    wfbc tests/test_uci.bas src/uci.bas src/proc.bas src/rules.bas -x $W/tests/test_uci.exe
    wfbc tests/test_opponent.bas src/uci.bas src/proc.bas src/rules.bas src/game.bas src/opponent.bas -x $W/tests/test_opponent.exe
    # run-time files next to the program
    cp "$SDLW/bin/SDL2.dll" $W/
    cp lib/win32/bass.dll $W/
    rm -rf $W/data $W/fonts
    cp -r data fonts $W/
    cp tests/data/*.txt $W/tests/data/
    # Stockfish 19 for 32-bit Windows (built with tools/build_stockfish_win32.sh), if present
    if ls engines/win32/*.exe >/dev/null 2>&1; then
        mkdir -p $W/engines/win32
        cp engines/win32/*.exe engines/win32/Stockfish-COPYING.txt $W/engines/win32/
    fi
    echo "Done (win32)."
    exit 0
fi

echo "Building chessteacher..."
$FBC $FLAGS chessteacher.bas $CORE $TEXT $ENG $LEARN $TOUR $AIM $NET $APP -x chessteacher
echo "Building the built-in engine..."
$FBC $FLAGS ctengine.bas src/rules.bas -x engines/ctengine

echo "Building tests..."
$FBC $FLAGS tests/test_rules.bas src/rules.bas -x tests/test_rules
$FBC $FLAGS tests/test_game.bas $CORE -x tests/test_game
$FBC $FLAGS tests/test_bidi.bas src/bidi.bas -x tests/test_bidi
$FBC $FLAGS tests/test_storage.bas src/storage.bas src/i18n.bas -x tests/test_storage
$FBC $FLAGS tests/test_text.bas $TEXT src/i18n.bas src/storage.bas -x tests/test_text
$FBC $FLAGS tests/fake_engine.bas src/rules.bas -x tests/fake_engine
$FBC $FLAGS tests/test_uci.bas src/uci.bas src/proc.bas src/rules.bas -x tests/test_uci
$FBC $FLAGS tests/test_opponent.bas src/uci.bas src/proc.bas src/rules.bas src/game.bas src/opponent.bas -x tests/test_opponent
$FBC $FLAGS tests/test_course.bas $LEARN src/rules.bas src/game.bas src/pgn.bas src/i18n.bas src/storage.bas src/uci.bas src/proc.bas -x tests/test_course
$FBC $FLAGS tests/test_tutor.bas src/tutor.bas src/rules.bas src/i18n.bas src/storage.bas -x tests/test_tutor
$FBC $FLAGS tests/test_progress.bas src/progress.bas src/storage.bas -x tests/test_progress
$FBC $FLAGS tests/test_planner.bas $LEARN src/rules.bas src/game.bas src/pgn.bas src/i18n.bas src/storage.bas src/uci.bas src/proc.bas -x tests/test_planner
$FBC $FLAGS tests/test_backup.bas src/backup.bas src/storage.bas -x tests/test_backup
$FBC $FLAGS tests/test_tournament.bas src/tournament.bas src/opponent.bas src/uci.bas src/proc.bas src/rules.bas src/storage.bas src/i18n.bas -x tests/test_tournament
$FBC $FLAGS tests/test_rating.bas src/rating.bas src/history.bas src/progress.bas src/tournament.bas src/opponent.bas src/uci.bas src/proc.bas src/rules.bas src/storage.bas src/i18n.bas -x tests/test_rating
$FBC $FLAGS tests/test_json.bas src/json.bas -x tests/test_json
$FBC $FLAGS tests/test_ai.bas $AIM -x tests/test_ai
$FBC $FLAGS tests/test_online.bas $NET src/json.bas -x tests/test_online
$FBC $FLAGS tests/test_famous.bas src/famous.bas src/pgn.bas src/game.bas src/rules.bas src/storage.bas src/i18n.bas -x tests/test_famous
$FBC $FLAGS tests/probe.bas src/uci.bas src/proc.bas src/rules.bas -x tests/probe
$FBC $FLAGS tests/test_analysis.bas $LEARN src/rules.bas src/game.bas src/pgn.bas src/i18n.bas src/storage.bas src/uci.bas src/proc.bas -x tests/test_analysis
$FBC $FLAGS tests/match.bas src/uci.bas src/proc.bas src/rules.bas src/game.bas src/opponent.bas -x tests/match

if [ "$1" = "test" ]; then
    ./tests/test_rules
    ./tests/test_game
    ./tests/test_bidi
    ./tests/test_storage
    ./tests/test_text
    ./tests/test_uci
    ./tests/test_opponent
    ./tests/test_course
    ./tests/test_tutor
    ./tests/test_progress
    ./tests/test_planner
    ./tests/test_backup
    ./tests/test_analysis
    ./tests/test_famous
    ./tests/test_tournament
    ./tests/test_rating
    ./tests/test_json
    # online play: offline checks; with CT_ONLINE_URL set (a local Beginner Chess server, see
    # docs/ONLINE.md) also two clients playing each other - never the public server
    ./tests/test_online
    # AI requests against a local fake server (no real service is contacted)
    python3 tests/fake_ai_server.py 18471 & FAKE_PID=$!
    sleep 0.5
    ./tests/test_ai
    kill $FAKE_PID 2>/dev/null
fi
echo "Done."
