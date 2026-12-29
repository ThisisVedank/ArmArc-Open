#!/bin/bash
# Generate only our own PE32+ programs, with imports resolved by name.
set -euo pipefail
cd "$(dirname "$0")"
clang="${CLANG:-clang}"
linker="${LLD_LINK:-lld-link}"
if [[ -z "${LLD_LINK:-}" ]] && ! command -v lld-link >/dev/null && command -v rustc >/dev/null; then
    host=$(rustc -vV | awk '/^host:/ {print $2}')
    linker="$(rustc --print sysroot)/lib/rustlib/$host/bin/gcc-ld/lld-link"
fi
if ! command -v "$linker" >/dev/null; then
    echo "Set LLD_LINK to a working LLVM lld-link executable." >&2
    exit 1
fi
stage=$(mktemp -d "${TMPDIR:-/tmp}/armarc-winfixtures.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
"$linker" /lib /machine:x64 /def:kernel32.def "/out:$stage/kernel32.lib"
for source in *.s; do
    name=${source%.s}
    "$clang" --target=x86_64-pc-windows-msvc -c "$source" -o "$stage/$name.obj"
    "$linker" /machine:x64 /entry:start /subsystem:console /nodefaultlib /fixed \
        /timestamp:0 "/out:$stage/$name.exe" "$stage/$name.obj" "$stage/kernel32.lib"
done
for binary in "$stage"/*.exe; do
    install -m 644 "$binary" .
done
