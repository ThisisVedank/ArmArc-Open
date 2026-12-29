#!/bin/bash
# Rebuild the small Windows programs. --check only compares the generated files.
set -euo pipefail
cd "$(dirname "$0")"
case "${1-}" in
    ""|--check) ;;
    *) echo "Usage: ./rebuild.sh [--check]" >&2; exit 2;;
esac
clang="${CLANG:-clang}"
linker="${LLD_LINK:-lld-link}"
if [[ -z "${LLD_LINK:-}" ]] && ! command -v lld-link >/dev/null && command -v rustc >/dev/null; then
    host=$(rustc -vV | awk '/^host:/ {print $2}')
    linker="$(rustc --print sysroot)/lib/rustlib/$host/bin/gcc-ld/lld-link"
fi
command -v "$linker" >/dev/null || { echo 'Set LLD_LINK to an LLVM lld-link executable.' >&2; exit 1; }
stage=$(mktemp -d "${TMPDIR:-/tmp}/armarc-holdouts.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
while IFS=$'\t' read -r file expected; do
    name=${file%.exe}
    "$clang" --target=x86_64-pc-windows-msvc -I. -c "$name.s" -o "$stage/$name.obj"
    "$linker" /machine:x64 /entry:start /subsystem:console /nodefaultlib /fixed /timestamp:0 "/out:$stage/$file" "$stage/$name.obj"
    if [[ "${1-}" = --check ]]; then
        cmp "$file" "$stage/$file"
    else
        install -m 644 "$stage/$file" .
    fi
done < cases.tsv
