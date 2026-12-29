#!/bin/bash
# Rebuild only this original guest. Clang and LLD supply all required tools.
set -euo pipefail
cd "$(dirname "$0")"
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
if [[ $# -gt 1 || (${1:-} != --check && -n ${1:-}) ]]; then
    echo 'Usage: ./games/aster/rebuild.sh [--check]' >&2
    exit 2
fi
stage=$(mktemp -d "${TMPDIR:-/tmp}/armarc-aster.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
for dll in kernel32 user32 d3d9; do
    "$link" /lib /machine:x64 "/def:$dll.def" "/out:$stage/$dll.lib"
done
"$compiler" --target=x86_64-pc-windows-msvc -std=c17 -Wall -Wextra -Werror \
    -O2 -ffreestanding -fno-builtin -fno-stack-protector -fno-jump-tables \
    -mno-sse -mno-sse2 -fno-vectorize -fno-slp-vectorize -fno-unroll-loops \
    -c aster.c -o "$stage/aster.obj"
"$link" /machine:x64 /entry:start /subsystem:windows /nodefaultlib /fixed /timestamp:0 \
    "/out:$stage/aster.exe" "$stage/aster.obj" "$stage/kernel32.lib" \
    "$stage/user32.lib" "$stage/d3d9.lib"
if [[ ${1:-} == --check ]]; then
    cmp "$stage/aster.exe" aster.exe
else
    install -m 644 "$stage/aster.exe" aster.exe
fi
