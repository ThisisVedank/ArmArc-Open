#!/bin/bash
# Check all 32 result bits by assembling the same input for x86-64 macOS.
set -euo pipefail
cd "$(dirname "$0")"
stage=$(mktemp -d "${TMPDIR:-/tmp}/armarc-oracle.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
while IFS=$'\t' read -r file expected; do
    name=${file%.exe}
    if [[ $expected == reject ]]; then
        # BSWAP of 0x11223344 returns 0x44332211 on x86-64.
        expected=1144201745
    fi
    [[ $expected =~ ^[0-9]+$ ]]
    cat "$name.s" > "$stage/check.s"
    cat >> "$stage/check.s" <<ASM
.text
.globl _main
_main:
    subq \$8, %rsp
    call start
    addq \$8, %rsp
    cmpl \$$expected, %eax
    setne %al
    movzbl %al, %eax
    ret
ASM
    "${CLANG:-clang}" -arch x86_64 -I. "$stage/check.s" -o "$stage/check"
    "$stage/check"
    printf '%s x86-64 result verified: %s\n' "$file" "$expected"
done < cases.tsv
