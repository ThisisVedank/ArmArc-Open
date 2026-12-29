#!/bin/bash
# Build our own Win64 guest, run both CPUs, and verify both native frame captures.
set -euo pipefail
cd "$(dirname "$0")/../.."
root=$PWD
clang="${CLANG:-clang}"
linker="${LLD_LINK:-lld-link}"
if [[ -z "${LLD_LINK:-}" ]] && ! command -v lld-link >/dev/null && command -v rustc >/dev/null; then
    host=$(rustc -vV | awk '/^host:/ {print $2}')
    linker="$(rustc --print sysroot)/lib/rustlib/$host/bin/gcc-ld/lld-link"
fi
if ! command -v "$linker" >/dev/null; then
    echo "Set LLD_LINK to an LLVM lld-link executable." >&2
    exit 77
fi
./scripts/setup.sh
mkdir -p build
work=$(mktemp -d "$root/build/gdi-XXXXXXXX")
trap 'rm -rf "$work"' EXIT
(cd engine && "$root/.tools/blood" build --release -o "$work/engine")
cd "$work"

import_library() {
    local library=$1
    shift
    printf 'LIBRARY %s.dll\nEXPORTS\n' "$library" > "$library.def"
    printf '  %s\n' "$@" >> "$library.def"
    "$linker" /lib /machine:x64 "/def:$library.def" "/out:$library.lib"
}
import_library user32 CreateWindowExW DestroyWindow GetDC ReleaseDC
import_library kernel32 HeapAlloc HeapFree HeapReAlloc HeapSize GetProcessHeap ExitProcess \
    QueryPerformanceCounter QueryPerformanceFrequency
import_library gdi32 CreateDIBSection CreateCompatibleDC CreateCompatibleBitmap SelectObject \
    DeleteObject DeleteDC BitBlt StretchBlt GetDIBits GdiFlush
"$clang" --target=x86_64-pc-windows-msvc -std=c11 -O2 -Wall -Wextra -Werror \
    -ffreestanding -fno-builtin -fno-stack-protector -mno-sse -mno-sse2 -mno-mmx \
    -fno-vectorize -fno-slp-vectorize -fno-jump-tables -fno-unroll-loops \
    -fno-asynchronous-unwind-tables -mno-stack-arg-probe \
    -c "$root/validation/gdi/backbuffer.c" -o backbuffer.obj
"$linker" /machine:x64 /entry:start /subsystem:windows /nodefaultlib /fixed /timestamp:0 \
    /out:backbuffer.exe backbuffer.obj kernel32.lib gdi32.lib user32.lib

export ARMARC_NATIVE_CACHE="$work/cache" ARMARC_INPUT= ARMARC_FRAME_LIMIT=0
./engine interpret backbuffer.exe
./engine run backbuffer.exe
./engine capture backbuffer.exe scaled.ppm 1
./engine capture backbuffer.exe overlap.ppm 2
# Color k is RGB(3k, 2k, k). The 6x4 rows should contain these indices.
# scaled:  445566 445566 112233 112233
# overlap: 445566 444556 144553 111223
shasum -a 256 -c - <<'HASHES'
8d9e2801142e612506692820698bf11a0b6519445dcad238c8ecd455e1f96992  scaled.ppm
47cfb6fef17d9faa3dbea0e5dd51a2ff8200eadb1c09bcc71c72ef91e3c42adb  overlap.ppm
HASHES
