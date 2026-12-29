#!/bin/bash
# Opt-in Windows guest built directly from the author's pinned public sources.
set -euo pipefail
cd "$(dirname "$0")/../.."
root=$(pwd -P)
source_dir="$root/external/native"
engine="$root/bin/armarc-engine"
fail() { echo "$*" >&2; exit 1; }
usage() { echo "Usage: ./external/native/water-sort.sh --prepare | --inspect | --run | --solve | --matrix | --compare | --compare-full" >&2; exit 2; }
[[ $# == 1 ]] || usage
mode=$1
case $mode in
    --prepare) ;;
    --inspect|--run|--solve|--matrix|--compare|--compare-full) [[ -x $engine ]] || fail "Build bin/armarc-engine first. See docs/native-search.md." ;;
    *) usage ;;
esac

linker=${LLD_LINK:-lld-link}
if [[ -z ${LLD_LINK:-} ]] && ! command -v lld-link >/dev/null && command -v rustc >/dev/null; then
    host=$(rustc -vV | awk '/^host:/ {print $2}')
    linker="$(rustc --print sysroot)/lib/rustlib/$host/bin/gcc-ld/lld-link"
fi
linker=$(command -v "$linker") || fail "Set LLD_LINK to LLVM lld-link."
[[ $linker == /* ]] || linker="$root/$linker"
[[ -x $linker ]] || fail "Cannot execute $linker"
umask 077
export LC_ALL=C
base="$root/build/native-search"
[[ ! -L "$root/build" && ! -L $base ]] || fail "Refusing a linked build directory."
mkdir -p "$base"
stage=$(mktemp -d "$base/water-XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
cd "$stage"

commit=ffe8e8cc0748feaeb40303f5427ea36dbc9d32bb
origin="https://raw.githubusercontent.com/skeeto/scratch/$commit"
fetch() {
    local file=${1##*/} digest=$2
    curl -q --proto '=https' --max-time 40 --max-filesize 131072 -fsS "$origin/$1" -o "$file"
    echo "$digest  $file" | shasum -a 256 -c - || fail "Unexpected upstream content. No code compiled."
}
fetch UNLICENSE 7e12e5df4bae12cb21581ba157ced20e1986a0508dd10d0e8a4ab9a4cf94e85c
fetch water-sort/main_windows.c ae47335a674239474b37c1ed76dee61e8fcf7546d4cd6ba37a14cf5ba296d3b7
fetch water-sort/water-sort.c ce35afe0f1ee641f26d5b20ae1b7a1d50fa9f71a7914dceff1f944fc1661c4f4
fetch water-sort/seeds.txt 2a93d46ef79f309cde0bc421d9227230e23fa33621451ec03a46a3de298610db

# The upstream frontend declares its own Win32 prototypes. These import
# libraries contain symbol names only. All game code comes from upstream.
mkdir work
for lib in kernel32 user32 gdi32 msvcrt; do
    "$linker" /lib /machine:x64 "/def:$source_dir/$lib.def" "/out:work/$lib.lib"
done
awk '$1=="LIBRARY" {dll=$2} NF==1 && $1!="EXPORTS" {print dll "!" $1}' \
    "$source_dir"/{kernel32,user32,gdi32,msvcrt}.def | sort > work/expected
unset CPATH C_INCLUDE_PATH CPLUS_INCLUDE_PATH
build_guest() (
    cd "$stage"
    local output=$1
    shift
    xcrun clang --target=x86_64-pc-windows-msvc -std=c17 "$@" \
        -fno-stack-protector -fno-asynchronous-unwind-tables \
        -nostdinc -isystem "$(xcrun clang -print-resource-dir)/include" \
        -c main_windows.c -o work/main_windows.obj
    "$linker" /machine:x64 /entry:WinMainCRTStartup /nodefaultlib /subsystem:windows \
        /timestamp:0 "/out:$output" work/main_windows.obj \
        work/kernel32.lib work/user32.lib work/gdi32.lib work/msvcrt.lib

    # Check the generated PE and every imported symbol before guest execution.
    xcrun objdump -p "$output" > work/headers
    grep -Fq 'file format coff-x86-64' work/headers || fail "Expected an AMD64 Windows executable."
    awk '$1=="DLL" && $2=="Name:" {dll=$3; names=1; next}
         names && /^$/ {names=0}
         names && $1 ~ /^[0-9]+$/ {print dll "!" $2}' work/headers | sort > work/actual
    cmp -s work/expected work/actual || fail "Unexpected imported functions. No game ran."
    shasum -a 256 "$output"
)
game="$stage/water-sort.exe"
if [[ $mode != --matrix ]]; then
    build_guest water-sort.exe -O1 -fno-jump-tables
fi
if [[ $mode == --prepare ]]; then
    rm -rf work
    trap - EXIT
    echo "Kept the verified source, license and Windows executable in $stage."
    printf '%q play %q\n' "$engine" "$game"
    exit 0
fi

cd work
mkdir home tmp
clean=(/usr/bin/perl -e 'alarm 90; exec @ARGV or die "$!"' -- /usr/bin/env -i
       "HOME=$PWD/home" "TMPDIR=$PWD/tmp/" PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C)
if [[ $mode == --inspect ]]; then
    "${clean[@]}" "$engine" inspect "$game"
    exit 0
fi
# Keep a single engine version throughout all launches, even during a rebuild.
cp "$engine" armarc-engine
engine="$PWD/armarc-engine"
shasum -a 256 armarc-engine
(cd "$source_dir/verify" && "$root/.tools/blood" build --release -o "$stage/work/verify")

# The guest computes the active bottle during painting. Move the pointer
# ahead of each click, then leave time for the guest to repaint.
clicks() {
    printf '1\t%s\t87\t0\n3\t%s\t87\t1\n4\t%s\t87\t0\n' "$1" "$1" "$1"
    printf '5\t627\t712\t0\n7\t627\t712\t1\n8\t627\t712\t0\n'
}
clicks 57 > first.tsv
clicks 285 > third.tsv
printf '11\t85\n12\t-\n15\t81\n' > keys.tsv

guest() {
    local group=$1 opt=$2 name=$3 mouse=$4 prefix="$1/$3" trace=0 expected=hit limit=20
    shift 4
    if [[ $name == initial ]]; then expected=miss; fi
    if [[ $name == quit || $name == finish ]]; then trace=1; fi
    if [[ $mouse == solution ]]; then limit=360; fi
    "${clean[@]}" "ARMARC_NATIVE_CACHE=$PWD/$group/cache" "ARMARC_OPT=$opt" "ARMARC_TRACE=$trace" \
        "ARMARC_MOUSE=$PWD/$mouse.tsv" "ARMARC_INPUT=$PWD/keys.tsv" ARMARC_TEST_MILLIS=0 \
        ARMARC_STATS=1 "ARMARC_FRAME_LIMIT=$limit" ARMARC_BUDGET=10000000000 \
        "$engine" "$@" </dev/null > "$prefix.stdout" 2> "$prefix.stats" || {
            tail -12 "$prefix.stats" >&2
            fail "Water Sort failed during $prefix."
        }
    grep -q "^cache=$expected " "$prefix.stats" || fail "Expected a native cache $expected during $prefix."
    grep -Fxq 'guest_status=0' "$prefix.stats" || fail "Missing guest exit record for $prefix."
    [[ ! -s $prefix.stdout ]] || fail "Unexpected guest output for $prefix."
}

trace_check() {
    local prefix=$1 frames=$2
    grep -Fq " frames=$frames width=800 height=800" "$prefix.stats" || fail "Unexpected frame count on quit."
    grep -E '^[0-9]+[[:space:]][[:xdigit:]]{8}$' "$prefix.stats" > "$prefix.trace"
    [[ $(wc -l < "$prefix.trace") -eq $frames ]] || fail "Expected $frames frame tags."
}

replay() {
    local group=$1 opt=$2
    mkdir -p "$group/cache"
    guest "$group" "$opt" initial first capture "$game" "$PWD/$group/initial.ppm" 1
    guest "$group" "$opt" poured first capture "$game" "$PWD/$group/poured.ppm" 10
    guest "$group" "$opt" undo first capture "$game" "$PWD/$group/undo.ppm" 14
    guest "$group" "$opt" solvable third capture "$game" "$PWD/$group/solvable.ppm" 10
    (cd "$group" && ../verify)
    guest "$group" "$opt" quit first run "$game"
    trace_check "$group/quit" 15
    echo "PASS $group reused its native cache and exited after the quit command."
}

solve() {
    local group=$1 opt=$2
    ./verify --route > solution.tsv
    printf '350\t81\n' > keys.tsv
    guest "$group" "$opt" victory solution capture "$game" "$PWD/$group/victory.ppm" 346
    (cd "$group" && ../verify --victory)
    guest "$group" "$opt" finish solution run "$game"
    trace_check "$group/finish" 350
    echo "PASS the solved game exited normally at frame 350."
}

match_replay() {
    local file
    for file in initial.ppm poured.ppm undo.ppm solvable.ppm quit.trace; do
        cmp "$1/$file" "$2/$file" || fail "Inconsistent replay between $1 and $2."
    done
}

if [[ $mode == --matrix ]]; then
    for level in O1 O2 O3 Os Oz freestanding-Os; do
        game="$stage/water-sort-$level.exe"
        if [[ $level == freestanding-Os ]]; then
            # This profile reaches additional SIMD operations during a pour.
            build_guest "water-sort-$level.exe" -Os -ffreestanding -fno-builtin -fno-jump-tables
        else
            build_guest "water-sort-$level.exe" "-$level"
        fi
        "${clean[@]}" "$engine" inspect "$game"
        replay "$level" 1
        if [[ $level != O1 ]]; then match_replay O1 "$level"; fi
    done
    echo "PASS all six builds matched on four captures and 15 frame tags."
    exit 0
fi

"${clean[@]}" "$engine" inspect "$game"
if [[ $mode == --run || $mode == --solve ]]; then
    replay default 1
    if [[ $mode == --solve ]]; then solve default 1; fi
    exit 0
fi

# Warm each cache, compare complete captures, then time untraced replay pairs.
replay 0 0
replay 1 1
match_replay 0 1
input=first
if [[ $mode == --compare-full ]]; then
    solve 0 0
    solve 1 1
    cmp 0/victory.ppm 1/victory.ppm
    cmp 0/finish.trace 1/finish.trace
    input=solution
fi
for i in {1..20}; do
    if (( i % 2 )); then order=(0 1); else order=(1 0); fi
    for opt in "${order[@]}"; do guest "$opt" "$opt" "run$i" "$input" run "$game"; done
done
./verify "$mode" || fail "The paired timing report failed validation."
