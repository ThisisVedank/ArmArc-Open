#!/bin/bash
# The guest has no CRT or local dependencies. Keep all artifacts in build/.
set -euo pipefail
cd "$(dirname "$0")"
if [[ $# -gt 1 || (${1:-} != --check && -n ${1:-}) ]]; then
    echo 'Usage: ./validation/textures/rebuild.sh [--check]' >&2
    exit 2
fi
stage=../../build/d3d9-lab/guest
mkdir -p "$stage"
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
printf 'LIBRARY kernel32.dll\nEXPORTS\n ExitProcess\n GetStdHandle\n WriteFile\n' > "$stage/kernel32.def"
printf 'LIBRARY user32.dll\nEXPORTS\n CreateWindowExA\n' > "$stage/user32.def"
printf 'LIBRARY d3d9.dll\nEXPORTS\n Direct3DCreate9\n' > "$stage/d3d9.def"
for dll in kernel32 user32 d3d9; do
    "$link" /lib /machine:x64 "/def:$stage/$dll.def" "/out:$stage/$dll.lib"
done
"$compiler" --target=x86_64-pc-windows-msvc -std=c17 -Wall -Wextra -Werror \
    -O2 -ffreestanding -fno-builtin -fno-stack-protector -fno-jump-tables \
    -mno-sse -mno-sse2 -fno-vectorize -fno-slp-vectorize -fno-unroll-loops \
    -c textures.c -o "$stage/textures.obj"
"$link" /machine:x64 /entry:start /subsystem:console /nodefaultlib /fixed /timestamp:0 \
    "/out:$stage/textures.exe" "$stage/textures.obj" "$stage/kernel32.lib" \
    "$stage/user32.lib" "$stage/d3d9.lib"
if [[ ${1:-} == --check ]]; then
    cmp "$stage/textures.exe" textures.exe
fi
