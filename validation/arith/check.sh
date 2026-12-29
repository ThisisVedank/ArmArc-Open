#!/bin/bash
# Rosetta is an opt-in reference for this test only. No app code depends on it.
set -euo pipefail
cd "$(dirname "$0")/../.."
if [[ $(uname -sm) != 'Darwin arm64' ]] ||
   { [[ ! -x /usr/libexec/rosetta/runtime ]] &&
     ! /usr/sbin/pkgutil --pkg-info com.apple.pkg.RosettaUpdateAuto >/dev/null 2>&1; }; then
    echo 'This optional oracle requires an Apple Silicon Mac with Rosetta installed.' >&2
    exit 77
fi
./scripts/setup.sh
root=$PWD
mkdir -p build
package=$(mktemp -d "$root/build/arith-XXXXXXXX")
cp engine/ir.blood engine/arm_math{,_product,_select,_shift}.blood validation/arith/oracle.blood "$package/"
printf 'Package { name: "engine", entry: "engine.main" }\n' > "$package/package.blood"
(
    cd "$package"
    "$root/.tools/blood" check
    "$root/.tools/blood" lint
    "$root/.tools/blood" build --release -o oracle
)
scratch=$(mktemp -d "${TMPDIR:-/tmp}/armarc-arithmetic.XXXXXXXX")
trap 'rm -rf "$scratch"' EXIT
cd "$scratch"
"$package/oracle" prepare
xcrun clang -arch x86_64 intel.s -o intel
./intel > intel.out
# Each of the five live flags may be present or absent.
for mask in 0 1 4 5 64 65 68 69 128 129 132 133 192 193 196 197 \
            2048 2049 2052 2053 2112 2113 2116 2117 2176 2177 2180 2181 2240 2241 2244 2245; do
    "$package/oracle" emit "$mask"
    xcrun clang -arch arm64 arm.s -o arm
    ./arm > arm.out
    "$package/oracle" compare "$mask"
done
"$package/oracle" pairs
xcrun clang -arch x86_64 intel.s -o intel
xcrun clang -arch arm64 arm.s -o arm
./intel > intel.out
./arm > arm.out
"$package/oracle" compare-pairs
