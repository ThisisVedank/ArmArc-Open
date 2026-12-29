#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/build.sh
root="$PWD"
export BLOOD_CPU=native
mkdir -p build
out=$(mktemp -d "$PWD/build/native-XXXXXXXX")
echo "Saving generated code and raw measurements in $out"
{ .tools/blood --version; sysctl -n machdep.cpu.brand_string; sw_vers; date -u; } > "$out/host.txt"
# Separate packages ensure no linked objects are reused across workloads.
for name in sum call_sum; do
    pkg="$out/$name"
    mkdir -p "$pkg/generated"
    cp nativebench/*.blood "$pkg/"
    for mode in linked reference; do
        action=emit
        if [[ $mode == reference ]]; then action=emit-reference; fi
        ./bin/armarc "$action" "fixtures/$name.exe" | sed "s/_main/_armarc_$mode/g" > "$pkg/generated/$mode.s"
        xcrun clang -arch arm64 -mmacosx-version-min=15.0 -c "$pkg/generated/$mode.s" -o "$pkg/generated/$mode.o"
    done
    (
        cd "$pkg"
        xcrun ar rcs generated/libarmarc_native.a generated/linked.o generated/reference.o
        "$root/.tools/blood" test --engine native --release
        "$root/.tools/blood" check
        "$root/.tools/blood" lint
        "$root/.tools/blood" build --release -o generated/measure
        echo "$name"
        generated/measure | tee "$out/$name.txt"
    )
done
