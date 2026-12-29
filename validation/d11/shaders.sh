#!/bin/bash
# Optional DXBC regeneration. The PE rebuild itself never launches Wine.
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd -P)
fixtures="$root/validation/d11"
if [[ $# == 1 && $1 == --check ]]; then
    source_file="$fixtures/scene.hlsl"
elif [[ $# == 4 && $1 == --compile && $3 =~ ^[A-Za-z_][A-Za-z0-9_]*$ && $4 =~ ^(vs|ps)_[45]_0$ ]]; then
    source_file=$2
else
    echo 'Usage: ./validation/d11/shaders.sh --check | --compile input.hlsl Entry vs_5_0 > output.dxbc' >&2
    exit 2
fi
[[ -f $source_file ]] || { echo "Source file missing: $source_file" >&2; exit 2; }
wine=${D11_WINE:-"$root/.tools/compat/11.23/Wine Devel.app/Contents/Resources/wine/bin/wine"}
server=${wine%/*}/wineserver
if [[ $wine != /* || ! -x $wine || ! -x $server ]]; then
    echo "Set D11_WINE to an absolute Wine executable beside its wineserver." >&2
    exit 77
fi
compiler=${CLANG:-clang}
link=${LLD_LINK:-lld-link}
if [[ -z ${LLD_LINK:-} ]] && ! command -v lld-link >/dev/null && command -v rustc >/dev/null; then
    host=$(rustc -vV | awk '/^host:/ {print $2}')
    link="$(rustc --print sysroot)/lib/rustlib/$host/bin/gcc-ld/lld-link"
fi
if ! command -v "$link" >/dev/null; then
    echo "Set LLD_LINK to an LLVM lld-link executable." >&2
    exit 77
fi

umask 077
mkdir -p "$root/build/d11-guest-lab"
stage=$(mktemp -d "$root/build/d11-guest-lab/shaders.XXXXXXXX")
private_wine() {
    /usr/bin/env -i HOME="$stage/home" WINEPREFIX="$stage/wine" TMPDIR="$stage/tmp" \
        WINEDLLOVERRIDES='winemenubuilder.exe=d;mscoree,mshtml=' WINEDEBUG=-all MVK_CONFIG_LOG_LEVEL=0 \
        PATH=/usr/bin:/bin:/usr/sbin:/sbin USER="${USER:-}" LOGNAME="${LOGNAME:-}" \
        /usr/bin/perl -e 'alarm shift; exec @ARGV or die "$!"' -- "$@"
}
cleanup() {
    local status=$?
    cd "$root" || exit 1
    if [[ -d $stage/wine ]] && ! private_wine 30 "$server" -w; then
        echo "Could not confirm Wine shutdown. Keeping its private files in $stage" >&2
        exit 1
    fi
    rm -rf "$stage"
    exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir "$stage/home" "$stage/tmp"
cp "$source_file" "$stage/scene.hlsl"
cd "$stage"
xxd -i scene.hlsl > source.h
printf 'LIBRARY d3dcompiler_47.dll\nEXPORTS\n  D3DCompile\n' > d3dcompiler.def
printf 'LIBRARY kernel32.dll\nEXPORTS\n  ExitProcess\n  WriteFile\n  GetStdHandle\n' > kernel32.def
for dll in kernel32 d3dcompiler; do
    "$link" /lib /machine:x64 "/def:$dll.def" "/out:$dll.lib"
done

compile_shader() {
    local entry=$1 profile=$2 name=$3
    "$compiler" --target=x86_64-pc-windows-msvc -std=c17 -ffreestanding -O2 \
        -Wall -Werror -Wextra -fno-builtin -fno-stack-protector \
        "-DENTRY=\"$entry\"" "-DPROFILE=\"$profile\"" -I. -c "$fixtures/compile.c" -o "$name.obj"
    "$link" /machine:x64 /entry:start /subsystem:console /nodefaultlib /fixed /timestamp:0 \
        "/out:$name.exe" "$name.obj" kernel32.lib d3dcompiler.lib
    private_wine 90 "$wine" "$stage/$name.exe" > "$name.dxbc"
    [[ $(head -c 4 "$name.dxbc") == DXBC ]] || { echo "Compiler emitted invalid output." >&2; exit 1; }
}
if [[ $1 == --compile ]]; then
    compile_shader "$3" "$4" output
    cat output.dxbc
else
    compile_shader VSMain vs_5_0 vertex
    compile_shader PSMain ps_5_0 pixel
    compile_shader PSSwizzle ps_5_0 swizzle
    for name in vertex pixel swizzle; do
        cmp "$name.dxbc" "$fixtures/$name.dxbc"
    done
fi
