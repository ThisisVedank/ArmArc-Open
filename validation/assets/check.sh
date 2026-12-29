#!/bin/bash
# Build a trusted, CRT-free PE. Only a deliberately chosen test directory is visible.
set -euo pipefail
cd "$(dirname "$0")/../.."
root=$(pwd -P)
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
work=$(mktemp -d "$root/build/assets-XXXXXXXX")
trap 'rm -rf "$work"' EXIT
(cd engine && "$root/.tools/blood" build --release -o "$work/engine")
cd "$work"
printf 'LIBRARY kernel32.dll\nEXPORTS\n' > kernel32.def
printf '  %s\n' CreateFileA CreateFileW GetFileSize GetFileSizeEx SetFilePointer SetFilePointerEx \
    ReadFile WriteFile GetStdHandle GetLastError CloseHandle ExitProcess >> kernel32.def
"$linker" /lib /machine:x64 /def:kernel32.def /out:kernel32.lib
"$clang" --target=x86_64-pc-windows-msvc -std=c11 -O2 -Wall -Wextra -Werror \
    -ffreestanding -fno-builtin -fno-stack-protector -mno-sse -mno-sse2 -mno-mmx \
    -fno-vectorize -fno-slp-vectorize -fno-jump-tables -fno-unroll-loops \
    -fno-asynchronous-unwind-tables -mno-stack-arg-probe \
    -c "$root/validation/assets/reader.c" -o reader.obj
"$linker" /machine:x64 /entry:start /subsystem:console /nodefaultlib /fixed /timestamp:0 \
    /out:reader.exe reader.obj kernel32.lib

unset ARMARC_ASSETS ARMARC_TEST_MILLIS ARMARC_TEST_RDRAND
export ARMARC_NATIVE_CACHE="$work/cache" ARMARC_INPUT= ARMARC_FRAME_LIMIT=0
mkdir -p "Game Resources/Data Files"
printf '\000\001\377\003\177\042\015\012' > expected
cp expected "Game Resources/Data Files/mixed.BIN"
# A guest cannot read a matching file in its working directory.
mkdir -p 'Data Files'
cp expected 'Data Files/Mixed.bin'
rc=0
./engine run reader.exe > no-assets.out || rc=$?
[[ $rc == 77 && ! -s no-assets.out ]]
ARMARC_ASSETS="Game Resources" ./engine interpret reader.exe > reference.out
ARMARC_ASSETS="$work/Game Resources" ./engine run reader.exe > native.out
cmp expected reference.out
cmp expected native.out
cmp expected "Game Resources/Data Files/mixed.BIN"

expect_rejection() {
    local rc=0
    ARMARC_ASSETS="$1" ./engine interpret reader.exe > rejected.out 2> rejected.log || rc=$?
    if [[ $rc != 5 || -s rejected.out ]]; then
        cat rejected.log >&2
        echo "Expected rejection of $1, got status $rc" >&2
        exit 1
    fi
}
mkdir -p bad/{link,hardlink,fifo,oversized,deep,device}
ln -s "$work/Game Resources" alias
ln -s "$work/expected" bad/link/linked
ln expected bad/hardlink/second
mkfifo bad/fifo/pipe
dd if=/dev/zero of=bad/oversized/large bs=1 count=1 seek=33554432 2>/dev/null
mkdir -p bad/deep/a/b/c/d/e/f/g/h/i/j/k/l/m/n/o/p/q
touch bad/device/CON.txt
for path in alias 'alias/Data Files' '../outside' bad/*; do expect_rejection "$path"; done
echo 'Virtual asset reads, guest errors, isolation and rejected paths passed.'
