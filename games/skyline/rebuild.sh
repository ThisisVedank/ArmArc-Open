#!/bin/bash
# Build the standalone Windows guest, separate from the Blood runtime.
set -euo pipefail
cd "$(dirname "$0")"
clang="${CLANG:-clang}"
linker="${LLD_LINK:-lld-link}"
if [[ -z "${LLD_LINK:-}" ]] && ! command -v lld-link >/dev/null && command -v rustc >/dev/null; then
    host=$(rustc -vV | awk '/^host:/ {print $2}')
    linker="$(rustc --print sysroot)/lib/rustlib/$host/bin/gcc-ld/lld-link"
fi
if ! command -v "$linker" >/dev/null; then
    echo "Set LLD_LINK to an LLVM lld-link executable." >&2
    exit 1
fi
mkdir -p ../../build
stage=$(mktemp -d "../../build/skyline-XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
for name in gdi32 kernel32 user32; do
    "$linker" /lib /machine:x64 "/def:$name.def" "/out:$stage/$name.lib"
done
"$clang" --target=x86_64-pc-windows-msvc -std=c11 -O2 -Wall -Wextra -Werror \
    -ffreestanding -fno-builtin -fno-stack-protector -mno-sse -mno-sse2 -mno-mmx \
    -fno-vectorize -fno-slp-vectorize -fno-jump-tables -fno-unroll-loops \
    -fno-asynchronous-unwind-tables -mno-stack-arg-probe -c prism.c -o "$stage/prism.obj"
"$linker" /machine:x64 /entry:start /subsystem:windows /nodefaultlib /fixed \
    /timestamp:0 "/out:$stage/prism.exe" "$stage/prism.obj" "$stage/"*.lib
if [[ "${1:-}" = --check ]]; then
    cmp "$stage/prism.exe" prism.exe
    echo 'prism.exe matches source'
else
    install -m 644 "$stage/prism.exe" prism.exe
fi
