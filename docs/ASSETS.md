# Asset manifest

Every file bundled with Chess Teacher, with its source and licence. Add a row before adding any asset.

| Asset | Files | Source | Licence / attribution |
|-------|-------|--------|-----------------------|
| Noto Sans (Regular, Bold), Noto Sans Hebrew (Regular, Bold), Noto Sans Mono, Noto Sans Symbols 2 | `fonts/Noto*.ttf` | Google Noto fonts, copied from Debian package `fonts-noto-core` | SIL Open Font License 1.1 — `docs/licenses/OFL-1.1.txt`. Copyright the Noto Project Authors |
| DejaVu Sans | `fonts/DejaVuSans.ttf` | Debian package `fonts-dejavu-core` | Bitstream Vera Fonts licence + public-domain changes — `docs/licenses/DejaVu-copyright.txt` |
| GNU FreeSerif | `fonts/FreeSerif.ttf` | Debian package `fonts-freefont-ttf` | GPL-3+ with font exception — `docs/licenses/FreeFont-copyright.txt` |
| Chess piece images | none (drawn at run time from the chess glyphs U+2654–U+265F of the fonts above; "discs" style drawn by code) | — | licences of the fonts above |
| Board colours, interface themes | none (code) | original | project code |
| Sound effects (move, capture, castle, check, promotion, game end, illegal, success, mistake, click) | none (synthesised in `src/audio.bas`) | original | project code |
| Background music loop | none (synthesised in `src/audio.bas`) | original composition (chord arpeggios) | project code |
| Translations and help texts | `data/lang/en.txt`, `data/lang/he.txt` | written for this project | project |
| Course content (lessons, exercises, explanations, placement test) | `data/course/*.txt` | written for this project; positions composed for the exercises (standard patterns such as back-rank or smothered mate are common chess knowledge) | project |
| Famous game scores | `data/games/*.txt` | game scores (facts) checked against Wikipedia articles and Edward Winter's chesshistory.com (URL per game in `source`); commentary written for this project | facts / project |
| Opening plans | `data/openings/plans.txt` | opening names are standard terminology; the plans are original explanations | project |
| Unicode test data (tests only, not shipped with the program) | `tests/data/BidiCharacterTest.txt`, `tests/data/UnicodeData.txt` | unicode.org, UCD 16.0.0 | Unicode License (https://www.unicode.org/terms_of_use.html) |
| Built-in chess engine | `engines/ctengine`, `engines/ctengine.exe` (built from `ctengine.bas`) | written for this project; piece-square values adapted from the published "simplified evaluation function" tables | project code |
| Stockfish 19 (Windows x86 32-bit, cross-compiled here) | `engines/win32/stockfish-19-x86-32-*.exe`, `engines/win32/Stockfish-COPYING.txt` | built from the official sf_19 source + official network with a one-line incbin.h fix (docs/ENGINE.md) | GPL-3.0 — modified build; source + patch: `tools/build_stockfish_win32.sh` |
| Stockfish 19 (Linux x86-64, optional, local) | `engines/linux64/stockfish`, `engines/linux64/Stockfish-COPYING.txt` | official GitHub release `sf_19` | GPL-3.0 — a separate program; distributing it requires offering its source (github.com/official-stockfish/Stockfish) |

Third-party libraries (not assets): SDL2 (zlib, `docs/licenses/SDL2-zlib.txt`); BASS 2.4.18.3
(Un4seen Developments, proprietary, free for non-commercial use only,
`docs/licenses/BASS-licence-excerpt.txt`).

User files are the user's responsibility: music placed in `<data>/music` or `music/`, engines chosen
in the engine setup.
