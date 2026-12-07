# Third-party components in the Chess Teacher packages

| Component | Shipped as | Licence | Notes |
|-----------|-----------|---------|-------|
| FreeBASIC runtime (libfb/libfbmt) | linked into `chessteacher` | LGPL-2.1+ with static-linking exception (`licenses/FreeBASIC-runtime-LGPL.txt`, `licenses/FreeBASIC-runtime-exception.txt`) | |
| SDL2 2.30 | system library (Linux), `SDL2.dll` (Windows) | zlib (`licenses/SDL2-zlib.txt`) | |
| BASS 2.4 audio | `lib/linux64/libbass.so`, `bass.dll` | **proprietary**, free for non-commercial use (`licenses/BASS-licence-excerpt.txt`) | optional; the program runs silently without it |
| Stockfish 19 | `engines/linux64/stockfish` (official binary), `engines/win32/stockfish-19-*.exe` (built from the official `sf_19` source with `tools/build_stockfish_win32.sh`) | GPL-3.0 (`licenses/Stockfish-GPL-3.0.txt`) | separate program, talks UCI over pipes. Source: https://github.com/official-stockfish/Stockfish (tag `sf_19`) and the network `nn-1a298aa575a0.nnue` |
| Built-in engine `ctengine` | `engines/ctengine` | project code | |
| Noto Sans / Noto Sans Hebrew / Mono / Symbols 2 | `fonts/` | SIL OFL 1.1 (`licenses/OFL-1.1.txt`) | the program icon is drawn from the king of Noto Sans Symbols 2 |
| DejaVu Sans | `fonts/` | Bitstream Vera licence (`licenses/DejaVu-copyright.txt`) | |
| GNU FreeSerif | `fonts/` | GPL-3+ with font exception (`licenses/FreeFont-copyright.txt`) | |
| libcurl, libsecret (Linux) / WinHTTP, Credential Manager (Windows) | not shipped (system components, loaded only when the optional AI tutor or Play online is used) | curl licence / LGPL-2.1+ / Windows | |

The online server in `server/` (separate archive in the release, not part of the program packages) is the
Beginner Chess server (MIT); its Python dependencies and their licences are listed in `server/README.md`.

Course texts, famous-game commentary, opening plans and translations were written for this project;
famous game scores are facts with the sources named in each file (see docs/ASSETS.md).
