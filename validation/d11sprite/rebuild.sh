#!/bin/bash
# Rebuild the freestanding client using the recorded, original DXBC.
set -euo pipefail
cd "$(dirname "$0")"
if [[ $# -gt 1 || ( -n ${1:-} && ${1:-} != --check && ${1:-} != --check-shaders ) ]]; then
    echo 'Usage: ./validation/d11sprite/rebuild.sh [--check | --check-shaders]' >&2
    exit 2
fi
scratch=../../build/d11-guest-lab/sprite
mkdir -p "$scratch"
stage=$(mktemp -d "$scratch/rebuild.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
if [[ ${1:-} == --check-shaders ]]; then
    ../d11/shaders.sh --compile sprite.hlsl VSMain vs_5_0 > "$stage/rebuilt-vertex.dxbc"
    cmp "$stage/rebuilt-vertex.dxbc" vertex.dxbc
    ../d11/shaders.sh --compile sprite.hlsl PSMain ps_5_0 > "$stage/rebuilt-pixel.dxbc"
    cmp "$stage/rebuilt-pixel.dxbc" pixel.dxbc
    exit 0
fi
compiler=${CLANG:-clang}
link=${LLD_LINK:-lld-link}
if [[ -z ${LLD_LINK:-} ]] && ! command -v lld-link >/dev/null && command -v rustc >/dev/null; then
    host=$(rustc -vV | awk '/^host:/ {print $2}')
    link="$(rustc --print sysroot)/lib/rustlib/$host/bin/gcc-ld/lld-link"
fi
if ! command -v "$link" >/dev/null; then
    echo "Set LLD_LINK to an LLVM lld-link executable." >&2
    exit 1
fi
for shader in vertex pixel; do
    xxd -i "$shader.dxbc" | sed 's/^unsigned char /static const unsigned char /; /^unsigned int /d'
done > "$stage/shaders.h"
printf 'LIBRARY kernel32.dll\nEXPORTS\n  ExitProcess\n  GetCommandLineA\n  GetStdHandle\n  WriteFile\n' > "$stage/kernel32.def"
printf 'LIBRARY user32.dll\nEXPORTS\n  CreateWindowExA\n  DestroyWindow\n' > "$stage/user32.def"
printf 'LIBRARY d3d11.dll\nEXPORTS\n  D3D11CreateDeviceAndSwapChain\n' > "$stage/d3d11.def"
for dll in kernel32 user32 d3d11; do
    "$link" /lib /machine:x64 "/def:$stage/$dll.def" "/out:$stage/$dll.lib"
done
"$compiler" --target=x86_64-pc-windows-msvc -std=c17 -Wall -Wextra -Werror \
    -O2 -ffreestanding -fno-builtin -fno-stack-protector -fno-jump-tables \
    -mno-sse -mno-sse2 -fno-vectorize -fno-slp-vectorize -fno-unroll-loops \
    -I"$stage" -c sprite.c -o "$stage/sprite.obj"
"$link" /machine:x64 /entry:start /subsystem:console /nodefaultlib /fixed /timestamp:0 \
    "/out:$stage/sprite.exe" "$stage/sprite.obj" "$stage/kernel32.lib" \
    "$stage/user32.lib" "$stage/d3d11.lib"
if [[ ${1:-} == --check ]]; then
    cmp "$stage/sprite.exe" sprite.exe
else
    install -m 644 "$stage/sprite.exe" sprite.exe
fi
