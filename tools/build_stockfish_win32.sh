#!/bin/sh
# Cross-compiles Stockfish 19 for 32-bit Windows with zig (tested with zig 0.17.0).
# Output: engines/win32/stockfish-19-x86-32-sse41-popcnt.exe and stockfish-19-x86-32-sse2.exe
#
# Steps: official sf_19 source -> official NNUE network (SHA-256 checked by Stockfish's net.sh)
# -> one-line fix in incbin.h -> make with zig as the C++ compiler, LTO off.
# Verified: "bench" gives the same node count (2497913) as the official Linux x86-64 binary.
set -e
cd "$(dirname "$0")/.."
ROOT=$(pwd)
B=tools/sfbuild
mkdir -p $B engines/win32
cd $B
[ -d Stockfish-sf_19 ] || {
    curl -sfL -o sf19-src.tar.gz https://github.com/official-stockfish/Stockfish/archive/refs/tags/sf_19.tar.gz
    tar xzf sf19-src.tar.gz
}
cat > zigcxx-win32 <<'EOW'
#!/bin/sh
# - Stockfish uses __DATE__ in its version string; zig treats that as an error by default.
# - LTO is turned off (appended last): with LTO the 32-bit MinGW link loses libm/pthread
#   libcalls and the embedded network symbols.
exec zig c++ -target x86-windows-gnu -Wno-date-time "$@" -fno-lto
EOW
chmod +x zigcxx-win32
cd Stockfish-sf_19/src
sh ../scripts/net.sh
# incbin.h bug on 32-bit Windows: the ".global" directive lacks the "_" symbol prefix that the
# labels get, so the embedded network stays a local symbol and the link fails.
sed -i 's/^#  define INCBIN_GLOBAL(NAME)    ".global " INCBIN_STRINGIZE(INCBIN_PREFIX) #NAME "\\n"/#  define INCBIN_GLOBAL(NAME)    ".global " INCBIN_MANGLE INCBIN_STRINGIZE(INCBIN_PREFIX) #NAME "\\n"/' incbin/incbin.h
for ARCH in x86-32-sse41-popcnt x86-32-sse2; do
    make clean >/dev/null 2>&1 || true
    make -j8 build ARCH=$ARCH COMP=clang target_windows=yes COMPCXX="$PWD/../../zigcxx-win32"
    cp stockfish.exe "$ROOT/engines/win32/stockfish-19-$ARCH.exe"
done
cp ../Copying.txt "$ROOT/engines/win32/Stockfish-COPYING.txt"
echo "Built: $(ls "$ROOT"/engines/win32/*.exe)"
