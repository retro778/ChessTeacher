# Dependencies — verification record

Checked on 2026-10-26 on MX Linux (Debian 13 "trixie" base), kernel 7.2, x86_64.

## Toolchain

| Item | Found | Notes |
|------|-------|-------|
| FreeBASIC (Linux) | 1.20.0, linux-x86_64, `~/fbdev/bin/fbc` | native build target |
| FreeBASIC (Windows) | 1.10.1 winlibs gcc 9.3.0 package (`~/Downloads/...7z`), extracted to `tools/` | `fbc32.exe` runs under **wine 10.0** and produces working 32-bit Windows executables (cross-build). `tools/` is local only, not part of the program |
| gcc / python3 / ImageMagick / xdotool | present | used only for tests and screenshots |

No i686 MinGW cross compiler and no sudo rights are available on this machine.

## Libraries

| Library | Version | Licence | Use |
|---------|---------|---------|-----|
| SDL2 | Linux: system `libSDL2-2.0.so.0` (package `libsdl2-2.0-0`; link needs `libsdl2-dev`); Windows: SDL2 2.30.9 `i686-w64-mingw32` (`SDL2.dll`, from `SDL2-devel-2.30.9-mingw.zip`) | zlib | required: window, input, clipboard |
| BASS | 2.4.18.3 (`lib/linux64/libbass.so`, `lib/win32/bass.dll` i386) | **proprietary**, free for non-commercial use only (see `docs/licenses/BASS-licence-excerpt.txt`). Not open source | optional audio, loaded at run time |
| libc / Win32 API | system | — | — |

Not used: FreeType, HarfBuzz, FriBidi (available on Linux, but would need extra DLLs on Windows;
the program has its own font rasterizer and bidi algorithm instead), Electron, browsers.

### Optional AI tutor (milestone 8) - all loaded at run time, none needed to build or start
| Component | Platform | Licence | Use |
|-----------|----------|---------|-----|
| libcurl (`libcurl.so.4`, system package) | Linux | curl licence (MIT/X style) | HTTPS requests to the chosen AI service |
| libsecret (`libsecret-1.so.0`, system package) + a Secret Service (GNOME Keyring, KWallet, ...) | Linux | LGPL-2.1+ | storing API keys; without it keys are session-only |
| WinHTTP (`winhttp.dll`) | Windows (part of the system) | Windows | HTTPS requests |
| Credential Manager (`advapi32.dll` CredWriteW/CredReadW) | Windows (part of the system) | Windows | storing API keys |

## Fonts (bundled in `fonts/`)

| File | Licence |
|------|---------|
| NotoSans-Regular/Bold, NotoSansHebrew-Regular/Bold, NotoSansMono-Regular, NotoSansSymbols2-Regular | SIL Open Font License 1.1 (`docs/licenses/OFL-1.1.txt`) |
| DejaVuSans | Bitstream Vera licence + public domain changes (`docs/licenses/DejaVu-copyright.txt`) |
| FreeSerif | GPL-3+ with font exception (`docs/licenses/FreeFont-copyright.txt`) — used only for one piece style |

All are TrueType `glyf` fonts (checked), as required by the built-in rasterizer.

## Chess engine (milestone 3 — see docs/ENGINE.md)

* Stockfish 19 Linux x86-64 was downloaded (official release asset) to `engines/linux64/stockfish`
  (with its `Stockfish-COPYING.txt`, GPL-3.0); it is found automatically and used on Linux.
* A built-in UCI engine (`ctengine.bas`) is compiled for both targets; it is the Windows 32-bit engine.
* Stockfish 19 for 32-bit Windows: cross-compiled with the user's installed **zig 0.17.0**
  (`tools/build_stockfish_win32.sh`, details and verification in docs/ENGINE.md) →
  `engines/win32/stockfish-19-x86-32-sse41-popcnt.exe`, `stockfish-19-x86-32-sse2.exe`.

### Earlier findings

* **Stockfish 19** (released 2026-09-05, GPL-3.0) official assets: Linux x86-64, Windows x86-64,
  ARM, macOS. **No 32-bit Windows binary.** Checked every GitHub release from sf_7 to sf_19 and the
  current dev build: none has a 32-bit Windows asset.
* Stockfish can be compiled for 32-bit x86 (`ARCH=x86-32`), but that needs a C++ cross compiler
  (i686 MinGW-w64 g++ or similar); the FreeBASIC win32 package contains only the C compiler.
* Original plan (milestone 1, superseded by the zig build): the engine layer speaks plain UCI to any engine chosen in
  the engine setup screen. Linux uses Stockfish 19 x86-64. For Windows 32-bit the options are
  (a) a Stockfish 32-bit build made with a C++ cross toolchain, (b) another UCI engine that ships
  32-bit Windows builds, (c) a modest built-in engine written in FreeBASIC for beginner levels and as
  a fallback when no engine is installed. The trade-offs (strength, licence, maintenance) will be
  documented before choosing.

## Rules reference

FIDE Laws of Chess (handbook version effective 1 January 2023): articles 3 (moves), 5 (completion),
6.9 (flag fall when the opponent cannot checkmate), 9.2 (threefold claim), 9.3 (fifty-move claim),
9.6 (fivefold and seventy-five-move automatic draws; checkmate takes precedence). See `docs/RULES.md`.
