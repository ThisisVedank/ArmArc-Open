#!/bin/bash
# Compare unchanged x64 guest output and prove that the opt-in backend ran.
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd -P)
engine=${1:-${ARMARC_ENGINE:-"$root/bin/armarc-engine"}}
if [[ $# -gt 1 || ! -f $engine || ! -x $engine || ${ARMARC_DXMT:-} != /*/d3d11.dylib ]]; then
    echo 'Usage: ARMARC_DXMT=/path/to/d3d11.dylib validation/dxmt/check.sh [path/to/armarc-engine]' >&2
    exit 2
fi
engine=$(realpath "$engine")
lib=$(cd "$(dirname "$ARMARC_DXMT")" && pwd -P)
base="$root/validation/d11sprite"
guest="$base/sprite.exe"
dawn="$root/validation/d11/crossing.exe"
read -r warp_sha <"$base/rgba.sha256"
sprite_batch='width=384 height=256 draws=2'
dawn_batch='width=512 height=288 draws=3'
mkdir -p "$root/build/dxmt"
work=$(mktemp -d "$root/build/dxmt/check.XXXXXXXX")
echo "DXMT validation logs in $work"
cd "$work"
export ARMARC_NATIVE_CACHE="$work/cache" ARMARC_INPUT="" ARMARC_FRAME_LIMIT=0 ARMARC_MUTE=1
export ARMARC_STATS=1 ARMARC_TRACE=0 ARMARC_ASSETS="" ARMARC_CONTROLLER="" ARMARC_SPATIAL=0
export ARMARC_PRESENT_QUEUE=0 ARMARC_DXMT="$lib/d3d11.dylib"
unset DXMT_CONFIG DXMT_CONFIG_FILE DXMT_LOG_PATH DXMT_LOG_LEVEL
libraries=("$lib/d3d11.dylib" "$lib/dxgi.dylib" "$lib/winemetal.dylib")
for binary in "$engine" "${libraries[@]}"; do
    lipo "$binary" -verify_arch arm64
done
shasum -a 256 "$engine" "$guest" "$dawn" "${libraries[@]}" >digests.txt
printf '%s  %s\n' b710f56282d63e4cedba49184a54a8d1a746a57c48d9af60aa9e1ea2bab85928 "$guest" | shasum -a 256 -c -
printf '%s  %s\n' a7bb01c723c489d6d3b9589ea1aff1cfe438735087a0fd1cf88ce517b5fbfd9a "$dawn" | shasum -a 256 -c -
otool -L "$engine" "${libraries[@]}" >dependencies.txt

check_pixels() {
    [[ $(wc -c <"$1") -eq 393216 ]]
    printf '%s  %s\n' "$warp_sha" "$1" | shasum -a 256 -c -
}
check_images() {
    sed -nE 's/^dyld\[[0-9]+\]: (<[^>]*> )?(\/.*)$/\2/p' "$1.log" >"$1.images"
    grep -q . "$1.images"
    if grep -Ei '/(wine(64)?|ntdll|winemac|winemetal\.so|wineserver)([ /.]|$)' "$1.images"; then
        echo 'Unexpected Wine runtime image' >&2
        exit 1
    fi
}
check_backend() {
    local count=$2 batch=$3
    # A staging copy and a Present each render once. Only the final device
    # release belongs to the entire session, including the 180-frame demo.
    [[ $(grep -cxF "ArmArc DXMT readback $batch released=ok" "$1.log") -eq $count ]]
    [[ $(grep -cF 'Using feature level D3D_FEATURE_LEVEL_11_0' "$1.log") -eq 1 ]]
    [[ $(grep -c '^ArmArc DXMT device ' "$1.log") -eq 1 ]]
    grep -qxF "ArmArc DXMT device frames=$count released=ok" "$1.log"
    check_images "$1"
    grep -qF '/Metal.framework/' "$1.images"
    for dylib in "${libraries[@]}"; do
        grep -qxF "$dylib" "$1.images"
    done
}

# Keep the built-in renderer functional without loading DXMT.
ARMARC_DXMT="" DYLD_PRINT_LIBRARIES=1 "$engine" run "$guest" --rgba >builtin.rgba 2>builtin.log
check_pixels builtin.rgba
check_images builtin
if grep -Eq '/(d3d11|dxgi|winemetal)\.dylib$' builtin.images || grep -qF 'ArmArc DXMT' builtin.log; then
    echo 'DXMT was active without opt-in' >&2
    exit 1
fi

# A missing opt-in library must stop the guest instead of producing fallback pixels.
if ARMARC_DXMT="$work/missing/d3d11.dylib" "$engine" run "$guest" --rgba >missing.rgba 2>missing.log; then
    echo 'Missing DXMT library was ignored' >&2
    exit 1
fi
grep -qF 'DXMT: Cannot load' missing.log
[[ ! -s missing.rgba ]]

for mode in interpret run; do
    for signal in verify rgba; do
        name="$mode-$signal"
        DYLD_PRINT_LIBRARIES=1 "$engine" "$mode" "$guest" "--$signal" >"$name.out" 2>"$name.log"
        check_backend "$name" 2 "$sprite_batch"
        if [[ $signal == verify ]]; then
            cmp "$base/windows.txt" "$name.out"
        else
            check_pixels "$name.out"
        fi
    done
    name="$mode-dawn"
    DYLD_PRINT_LIBRARIES=1 "$engine" "$mode" "$dawn" --verify >"$name.out" 2>"$name.log"
    check_backend "$name" 2 "$dawn_batch"
    cmp "$root/validation/d11/windows.txt" "$name.out"

    # Check the same 180 vertex tags used by validation/d11/check.sh.
    name="$mode-demo"
    ARMARC_TRACE=1 DYLD_PRINT_LIBRARIES=1 "$engine" "$mode" "$dawn" --demo >"$name.out" 2>"$name.log"
    [[ ! -s "$name.out" ]]
    check_backend "$name" 180 "$dawn_batch"
    grep -E $'^[0-9]+\t[0-9a-f]{8}$' "$name.log" >"$name.trace"
    printf '%s  %s\n' 5b34e3eb9c9e62eee7c8c3ba5bb64e42b7ec11545d562bd5c3a2965811fce5e3 "$name.trace" | shasum -a 256 -c -
done

# Also exercise the guest's Present event after its staging readback.
DYLD_PRINT_LIBRARIES=1 "$engine" capture "$guest" "$work/frame.ppm" 1 --verify >capture.out 2>capture.log
check_backend capture 2 "$sprite_batch"
cmp "$base/windows.txt" capture.out
printf '%s  frame.ppm\n' 985df3fed9b665c4cc7281c168e4d9681b611c0853b6e6dd14d36dc2b211b89b | shasum -a 256 -c -
# --verify paints zero-based frame 90. Rendering it in isolation and after
# the first 90 frames must yield identical pixels on the same backend.
DYLD_PRINT_LIBRARIES=1 "$engine" capture "$dawn" "$work/dawn-still.ppm" 1 --verify >still.out 2>still.log
check_backend still 2 "$dawn_batch"
cmp "$root/validation/d11/windows.txt" still.out
DYLD_PRINT_LIBRARIES=1 "$engine" capture "$dawn" "$work/dawn-moving.ppm" 91 --demo >moving.out 2>moving.log
check_backend moving 91 "$dawn_batch"
[[ -s dawn-moving.ppm && ! -s moving.out ]]
cmp dawn-still.ppm dawn-moving.ppm

if [[ ${ARMARC_DXMT_WINDOW_TEST:-0} == 1 ]]; then
    ARMARC_FRAME_LIMIT=180 DYLD_PRINT_LIBRARIES=1 "$engine" play "$dawn" --demo >window.out 2>window.log
    check_backend window 180 "$dawn_batch"
    grep -q ' frames=180 width=512 height=288$' window.log
    [[ ! -s window.out ]]
    echo 'PASS. Dawn Crossing completed 180 frames in a native window.'
fi
echo 'PASS. Native DXMT matched 78 Windows samples, the Moonmoth frame and 180 Dawn Crossing tags with one device per session.'
