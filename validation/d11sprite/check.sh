#!/bin/bash
# Compare staging reads and the presented frame against Windows WARP.
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd -P)
base="$root/validation/d11sprite"
engine=${1:-${ARMARC_ENGINE:-"$root/bin/armarc-engine"}}
blood="$root/.tools/blood"
if [[ $# -gt 1 || ! -f $engine || ! -x $engine ]]; then
    echo 'Usage: ./validation/d11sprite/check.sh [path/to/armarc-engine]' >&2
    exit 2
fi
if [[ ! -x $blood ]]; then
    echo "The Moonmoth reference check requires $blood." >&2
    exit 2
fi
[[ $(wc -c < "$base/windows.txt") -eq 432 ]] || {
    echo 'Expected 48 Windows samples in windows.txt.' >&2
    exit 1
}
read -r warp_sha < "$base/rgba.sha256"
mkdir -p "$root/build/d11-guest-lab/sprite"
work=$(mktemp -d "$root/build/d11-guest-lab/sprite/check.XXXXXXXX")
cleanup() {
    if [[ $? == 0 ]]; then
        rm -rf "$work"
    else
        if [[ -s $work/reference.log ]]; then cat "$work/reference.log" >&2; fi
        echo "Moonmoth check failed. Inspect $work" >&2
    fi
}
trap cleanup EXIT
export ARMARC_NATIVE_CACHE="$work/cache" ARMARC_INPUT="" ARMARC_FRAME_LIMIT=0
export ARMARC_MUTE=1 ARMARC_STATS=0 ARMARC_TRACE=0 ARMARC_ASSETS="" ARMARC_CONTROLLER=""
check_image() {
    local path=$1 size=$2 expected=$3 actual
    actual=$(shasum -a 256 < "$path" | cut -d ' ' -f 1)
    if [[ $(wc -c < "$path") -ne $size || "$actual" != "$expected" ]]; then
        echo "Unexpected image in $path. Expected $expected, got $actual." >&2
        exit 1
    fi
}
check_pair() {
    local mode=$1 name="$work/$1-$2"
    shift 2
    "$engine" "$mode" "$base/sprite.exe" --verify "$@" > "$name.txt"
    cmp "$base/windows.txt" "$name.txt"
    "$engine" "$mode" "$base/sprite.exe" --rgba "$@" > "$name.rgba"
    check_image "$name.rgba" 393216 "$warp_sha"
}
for mode in interpret run; do
    check_pair "$mode" default
    check_pair "$mode" warp --warp
done
# P6 header and the same WARP pixels in RGB order with alpha removed.
"$engine" capture "$base/sprite.exe" "$work/frame.ppm" 1 --verify > "$work/frame.txt"
cmp "$base/windows.txt" "$work/frame.txt"
check_image "$work/frame.ppm" 294927 985df3fed9b665c4cc7281c168e4d9681b611c0853b6e6dd14d36dc2b211b89b

# Every file above already matched WARP exactly. Verify the separate
# Windows default readback in memory, without touching the rendered files.
(
    cd "$base/reference"
    "$blood" test --release
    "$blood" build --release -o "$work/reference"
    "$work/reference" "$work/run-warp.rgba" "$base/windows-default-delta.csv"
) > "$work/reference.log" 2>&1
