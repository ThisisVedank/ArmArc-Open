#!/bin/bash
# Build three native DXMT libraries in a fresh, private build directory.
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd -P)
if [[ $# -eq 2 && $1 == --ci-shaders ]]; then
    ci=$(cd "$2" && pwd -P)
elif [[ $# -eq 0 ]]; then
    ci=
    if ! xcrun --find metal >/dev/null || ! xcrun --find metallib >/dev/null; then
        echo 'Install the Xcode Metal toolchain, or see docs/dxmt-native.md for --ci-shaders.' >&2
        exit 2
    fi
else
    echo 'Usage: validation/dxmt/setup.sh [--ci-shaders directory-with-archives]' >&2
    exit 2
fi
[[ $(uname -sm) == 'Darwin arm64' ]] || { echo 'Run on native Apple Silicon.' >&2; exit 2; }
for tool in uv zstd clang++ xcrun xxd install_name_tool codesign; do
    command -v "$tool" >/dev/null || { echo "Missing $tool" >&2; exit 2; }
done

base="$root/build/dxmt"
mkdir -p "$base/archives"
work=$(mktemp -d "$base/build.XXXXXXXX")
echo "Native DXMT build logs and inputs in $work" >&2
exec 3>&1 >&2
cd "$work"
check() {
    printf '%s  %s\n' "$1" "$2" | shasum -a 256 -c -
}
# Use the existing LLVM archive from a pinned shader cache when available.
archive() {
    local name=$1 url=$2 sha=$3 file="$base/archives/$1"
    if [[ -n "$ci" && -f "$ci/$name" ]]; then
        file="$ci/$name"
    elif [[ ! -f $file ]]; then
        curl -fLsS --retry 2 --max-time 180 "$url" -o "$work/$name.part"
        check "$sha" "$work/$name.part"
        mv "$work/$name.part" "$file"
    fi
    check "$sha" "$file"
    ln -s "$file" "$name"
}

archive dxmt.tar.gz https://codeload.github.com/3Shain/dxmt/tar.gz/f9bff574266e135291e00099de2268738b1f72ce \
    06bf3976844b02dcd708ca388da42fbd5d1f37bf7d8e76e04d407da8a6eb7802
archive headers.tar.gz https://codeload.github.com/misyltoad/mingw-directx-headers/tar.gz/9df86f2341616ef1888ae59919feaa6d4fad693d \
    9c1b8bbfd2d6c758fac4d93c2808a46bc1eee429fe656b4f21b29e02615aa8aa
archive llvm15.conda https://conda.anaconda.org/conda-forge/osx-arm64/llvmdev-15.0.7-h4429f82_5.conda \
    f3d4009d64a5dd2755a90437162fb447879181f1b80fac42982c5827ef94fa3e

mkdir source llvm lib
tar -xf dxmt.tar.gz -C source --strip-components=1
mkdir -p source/include/native/directx
tar -xf headers.tar.gz -C source/include/native/directx --strip-components=1
unzip -p llvm15.conda 'pkg-*.tar.zst' | zstd -d | tar -xf - -C llvm
uv venv venv
uv pip install --python venv/bin/python meson==1.13.1 ninja==1.13.2
export PATH="$work/venv/bin:$PATH" GIT_CEILING_DIRECTORIES="$work"
meson setup out source --buildtype release -Dnative_llvm_path="$work/llvm" >setup.log 2>&1 || {
    tail -25 setup.log >&2; exit 1
}

rules=build.ninja
if [[ -n $ci ]]; then
    # The pinned CI builds embed the output of the four Metal shader jobs.
    # Only pass those verified shader resources to DXMT's header generators.
    check 0214667921e0d433168d702fb9488e1b23f793bbf91bd4f2cb171a6c4365ca53 "$ci/mac-cross.zip"
    check c6af11b0b29c1100fdc6d2fd7a4d590c8c2e897453a1214f71e7f2cf167ec0d4 "$ci/macos.zip"
    mkdir shaders
    unzip -p "$ci/mac-cross.zip" aarch64-unix/winemetal.so >shaders/cross
    unzip -p "$ci/macos.zip" d3d11.dylib >shaders/native
    resource() {
        dd if="shaders/$1" of="shaders/$2" bs=1 skip="$3" count="$4" 2>/dev/null
        check "$5" "shaders/$2"
    }
    resource cross air_msad.air 26253184 5152 fda73b9a7a91b11060737fd372678d18123f59142a22dd6f6ba2c5d36ffc3962
    resource cross air_samplepos.air 26258340 3488 0abefdee437628a5bdd26be6ebf1b099ec7c546260b3c937e9ddc40bd4287e80
    resource cross air_tessellation.air 26261832 59600 5b9863f69f950b5aabc87dd4b3914b6aa25de68ad8974015fedd3893ac808cd2
    resource native dxmt_command.metallib 1441860 164974 dc61ed7be50531806b8cc53cdbe537237328008ee5c377b4ceeded84a15ba7a6

    rules="ci-shaders.ninja"
    sed -E '
        s@^ COMMAND = /usr/bin/xcrun .*metal -o (src/airconv/darwin/libairconv.a.p/(air_.*\.air)) -c .*@ COMMAND = /bin/cp ../shaders/\2 \1@
        s@^build (src/dxmt/libdxmt.a.p/dxmt_command.metallib): CUSTOM_COMMAND .*@build \1: CUSTOM_COMMAND ../shaders/dxmt_command.metallib@
        s@^ COMMAND = /usr/bin/xcrun .*metallib -o (src/dxmt/libdxmt.a.p/dxmt_command.metallib) .*@ COMMAND = /bin/cp ../shaders/dxmt_command.metallib \1@
    ' out/build.ninja >"out/$rules"
    [[ $(grep -c '^ COMMAND = /bin/cp ../shaders/' "out/$rules") == 4 ]] || exit 1
fi
ninja -C out -f "$rules" -j 3 src/d3d11/d3d11.dylib >build.log 2>&1 || {
    tail -30 build.log >&2; exit 1
}

cp out/src/{dxgi/dxgi,d3d11/d3d11,nativemetal/winemetal}.dylib lib/
cd lib
install_name_tool -change @rpath/dxgi.dylib @loader_path/dxgi.dylib d3d11.dylib
for dylib in d3d11.dylib dxgi.dylib; do
    install_name_tool -change @rpath/winemetal.dylib @loader_path/winemetal.dylib "$dylib"
    codesign --force -s - "$dylib"
done
for dylib in *.dylib; do
    lipo "$dylib" -verify_arch arm64
    codesign --verify "$dylib"
done
otool -L ./*.dylib >../dependencies.log
shasum -a 256 ./*.dylib >../libraries.sha256
printf '%s\n' "$PWD/d3d11.dylib" >&3
