#!/bin/bash
# Opt-in integration check. Only the project's own success cases run.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/.."
if [[ $# -gt 1 || ($# -eq 1 && ${1-} != --with-x86) ]]; then
    echo "Usage: ./compat/smoke.sh [--with-x86]" >&2
    exit 2
fi
cli=./bin/armarc-compat
bindir="$PWD/.tools/compat/11.23/Wine Devel.app/Contents/Resources/wine/bin"
export ARMARC_WINE="$bindir/wine"
[[ -x $cli && -x $ARMARC_WINE && -x $bindir/wineserver ]] ||
    { echo "Run ./scripts/compat-setup.sh with ARMARC_WINE unset first." >&2; exit 1; }
mkdir -p build/compat-check
available=$(df -k build/compat-check | awk 'END {print $4}')
[[ $available =~ ^[0-9]+$ && $available -ge 1048576 ]] ||
    { echo "Provide at least 1 GiB of free space for the smoke test." >&2; exit 1; }
stage=$(mktemp -d "$PWD/build/compat-check/test-XXXXXXXX")
if [[ ${1-} == --with-x86 ]]; then
    linker=${LLD_LINK:-lld-link}
    if [[ -z ${LLD_LINK:-} ]] && ! command -v lld-link >/dev/null && command -v rustc >/dev/null; then
        host=$(rustc -vV | awk '/^host:/ {print $2}')
        linker="$(rustc --print sysroot)/lib/rustlib/$host/bin/gcc-ld/lld-link"
    fi
    command -v "$linker" >/dev/null ||
        { echo "Set LLD_LINK to an LLVM lld-link executable." >&2; exit 1; }
    "${CLANG:-clang}" --target=i686-pc-windows-msvc -c compat/check32.s -o "$stage/check32.obj"
    "$linker" /machine:x86 /entry:start /subsystem:console /nodefaultlib /timestamp:0 \
        "/out:$stage/check32.exe" "$stage/check32.obj"
fi
export ARMARC_PREFIX_ROOT="$stage/isolated prefixes"
mkdir "$stage/game folder"
file="$stage/game folder/ArmArc & friends.exe"
cp winfixtures/hello.exe "$file"
"$cli" status "$file" > "$stage/status"
grep -Fxq 'prefix_state=new' "$stage/status"
[[ ! -e "$ARMARC_PREFIX_ROOT" ]]
prefix=$(sed -n 's/^prefix=//p' "$stage/status")
[[ $prefix = "$ARMARC_PREFIX_ROOT/"*/wine ]]
count=0
while IFS=$'\t' read -r name expected hex; do
    case "$name" in
        hello.exe|mutable.exe|high_regs.exe|cross_page.exe|split.exe|scene.exe) ;;
        *) continue ;;
    esac
    cp "winfixtures/$name" "$file"
    rc=0
    "$cli" run "$file" > "$stage/$name.out" 2> "$stage/$name.err" || rc=$?
    got=$(xxd -p "$stage/$name.out" | tr -d '\n')
    if [[ $hex = - ]]; then hex=''; fi
    if [[ $rc != "$expected" || $got != "$hex" ]]; then
        echo "Wine failed $name with exit $rc. See $stage/$name.err" >&2
        exit 1
    fi
    printf 'PASS %-20s exit=%d bytes=%d\n' "$name" "$rc" "$((${#got}/2))"
    count=$((count + 1))
done < winfixtures/cases.tsv
[[ $count = 6 ]]
if [[ ${1-} == --with-x86 ]]; then
    cp "$stage/check32.exe" "$file"
    "$cli" status "$file" > "$stage/x86.status"
    grep -Fxq 'architecture=x86' "$stage/x86.status"
    rc=0
    "$cli" run "$file" > "$stage/check32.out" 2> "$stage/check32.err" || rc=$?
    if [[ $rc != 42 || -s "$stage/check32.out" ]]; then
        echo "Wine failed x86 fixture with exit $rc. See $stage/check32.err" >&2
        exit 1
    fi
    echo 'PASS check32.exe          exit=42 bytes=0'
    count=$((count + 1))
fi
"$cli" status "$file" > "$stage/after"
grep -Fxq 'prefix_state=ready' "$stage/after"
grep -Fxq "prefix=$prefix" "$stage/after"
WINEPREFIX="$prefix" "$bindir/wineserver" -w
# Remove only the disposable state we just created, leaving test logs.
rm -rf "$ARMARC_PREFIX_ROOT"
echo "$count Wine cases passed. Logs in $stage"
