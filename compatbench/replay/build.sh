#!/bin/bash
# Build only a disposable guest. Never replace games/skyline/prism.exe.
set -euo pipefail
cd "$(dirname "$0")/../.."
if [[ $# -gt 1 || ($# -eq 1 && ${1-} != --check) ]]; then
    echo "Usage: ./compatbench/replay/build.sh [--check]" >&2
    exit 2
fi
linker=${LLD_LINK:-lld-link}
if [[ -z ${LLD_LINK:-} ]] && ! command -v lld-link >/dev/null && command -v rustc >/dev/null; then
    host=$(rustc -vV | awk '/^host:/ {print $2}')
    linker="$(rustc --print sysroot)/lib/rustlib/$host/bin/gcc-ld/lld-link"
fi
command -v "$linker" >/dev/null ||
    { echo "Set LLD_LINK to an LLVM lld-link executable." >&2; exit 1; }
mkdir -p build/compat-check
stage=$(mktemp -d "$PWD/build/compat-check/replay-XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
target=build/compat-check/prism-replay.exe
cp games/skyline/kernel32.def "$stage/kernel32.def"
printf '\n  QueryPerformanceCounter\n  QueryPerformanceFrequency\n' >> "$stage/kernel32.def"
"$linker" /lib /machine:x64 "/def:$stage/kernel32.def" "/out:$stage/kernel32.lib"
for name in gdi32 user32; do
    "$linker" /lib /machine:x64 "/def:games/skyline/$name.def" "/out:$stage/$name.lib"
done
"${CLANG:-clang}" --target=x86_64-pc-windows-msvc -std=c11 -O2 -Wall -Wextra -Werror \
    -ffreestanding -fno-builtin -fno-stack-protector -mno-sse -mno-sse2 -mno-mmx \
    -fno-vectorize -fno-slp-vectorize -fno-jump-tables -fno-unroll-loops \
    -fno-asynchronous-unwind-tables -mno-stack-arg-probe \
    -c compatbench/replay/replay.c -o "$stage/replay.obj"
"$linker" /machine:x64 /entry:start /subsystem:windows /nodefaultlib /fixed /timestamp:0 \
    "/out:$stage/prism-replay.exe" "$stage/replay.obj" "$stage/"*.lib
if [[ ${1-} == --check ]]; then
    cmp "$stage/prism-replay.exe" "$target"
    echo "$target matches source"
else
    [[ ! -L $target && ! -d $target ]] || { echo "Invalid output $target" >&2; exit 1; }
    mv "$stage/prism-replay.exe" "$target"
fi
