#!/bin/bash
# Regenerate the test executables with Clang's COFF assembler and LLVM LLD.
set -euo pipefail
cd "$(dirname "$0")/../fixtures"
clang="${CLANG:-clang}"
linker="${LLD_LINK:-lld-link}"
if [[ -z "${LLD_LINK:-}" ]] && ! command -v lld-link >/dev/null && command -v rustc >/dev/null; then
    # Some LLVM installations ship LLD only inside an existing Rust toolchain.
    host=$(rustc -vV | awk '/^host:/ {print $2}')
    linker="$(rustc --print sysroot)/lib/rustlib/$host/bin/gcc-ld/lld-link"
fi
if ! command -v "$linker" >/dev/null; then
    echo "Set LLD_LINK to the path of an LLVM lld-link binary." >&2
    exit 1
fi

stage=$(mktemp -d "${TMPDIR:-/tmp}/armarc-fixtures.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
for source in *.s; do
    name=${source%.s}
    "$clang" --target=x86_64-pc-windows-msvc -c "$source" -o "$stage/$name.obj"
    "$linker" /machine:x64 /entry:start /subsystem:console /nodefaultlib \
        /fixed /timestamp:0 "/out:$stage/$name.exe" "$stage/$name.obj"
done
for binary in "$stage"/*.exe; do
    install -m 644 "$binary" .
done
