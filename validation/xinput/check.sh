#!/bin/bash
# Assemble the guest and stage Blood sources privately. No input is posted.
set -euo pipefail
umask 077
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
blood="$root/.tools/blood"
if [[ ! -x "$blood" ]]; then
    echo 'Run scripts/setup.sh first.' >&2
    exit 2
fi
clang="${CLANG:-clang}"
linker="${LLD_LINK:-lld-link}"
if [[ -z ${LLD_LINK:-} ]] && ! command -v lld-link >/dev/null && command -v rustc >/dev/null; then
    host=$(rustc -vV | awk '/^host:/ {print $2}')
    linker="$(rustc --print sysroot)/lib/rustlib/$host/bin/gcc-ld/lld-link"
fi
if ! command -v "$linker" >/dev/null; then
    echo 'Set LLD_LINK to the LLVM lld-link executable.' >&2
    exit 77
fi
mkdir -p "$root/build/pad-lab"
stage=$(mktemp -d "$root/build/pad-lab/check.XXXXXXXX")
mkdir "$stage/snapshot"
cp "$root/engine/"{xinput*.blood,win32_memory.blood,abi.blood} "$stage/snapshot/"
cp "$here/package.fixture" "$stage/snapshot/package.blood"
cp "$here/snapshot.blood" "$stage/snapshot/"
(
    cd "$stage/snapshot"
    "$blood" check
    "$blood" lint
    BLOOD_NO_VERDICT_CACHE=1 "$blood" test --release --engine native
    "$blood" build --release -o snapshot
    ./snapshot
)
if [[ -n ${ARMARC_ENGINE:-} ]]; then
    cp "$ARMARC_ENGINE" "$stage/engine"
else
    mkdir "$stage/src"
    cp "$root/engine/"*.blood "$root/engine/package.lock" "$stage/src/"
    (cd "$stage/src" && "$blood" build --release -o "$stage/engine")
fi
cd "$stage"
check_status() {
    local expected=$1 controller=$2 replay=$3 actual=0
    ARMARC_CONTROLLER="$controller" ARMARC_INPUT="$replay" ARMARC_MUTE=1 \
        ./engine "$lane" "$dll.exe" || actual=$?
    if [[ "$actual" -ne "$expected" ]]; then
        echo "$dll $lane expected $expected, received $actual" >&2
        exit 1
    fi
}
for dll in xinput1_3 xinput1_4 xinput9_1_0; do
    printf 'LIBRARY %s.dll\nEXPORTS\nXInputGetState\nXInputGetCapabilities\nXInputSetState\n' "$dll" > "$dll.def"
    enable=0
    if [[ "$dll" != xinput9_1_0 ]]; then
        printf 'XInputEnable\n' >> "$dll.def"
        enable=1
    fi
    "$linker" /lib /machine:x64 "/def:$dll.def" "/out:$dll.lib"
    "$clang" --target=x86_64-pc-windows-msvc "-DXI_ENABLE=$enable" \
        -c "$here/probe.S" -o "$dll.obj"
    "$linker" /machine:x64 /entry:start /subsystem:console /nodefaultlib /fixed \
        /timestamp:0 "/out:$dll.exe" "$dll.obj" "$dll.lib"
    for lane in interpret run; do
        check_status 41 '' ''
        check_status 42 keyboard ''
        check_status 0 keyboard "$here/held.tsv"
        echo "$dll.dll $lane passed disconnected, neutral and replay cases"
    done
done
