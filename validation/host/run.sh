#!/bin/bash
# Build private copies only. Blood owns invocation, timing and verification.
set -euo pipefail
umask 077
cd "$(dirname "$0")"
here=$PWD
root="$(cd ../.. && pwd)"
blood="$root/.tools/blood"
if [[ ! -x "$blood" || ! -x "$root/bin/armarc-engine" ]]; then
    echo 'Build bin/armarc-engine with the local Blood toolchain first.' >&2
    exit 2
fi
arches=(arm64)
for arg in "$@"; do
    if [[ "$arg" == --rosetta ]]; then arches+=(x86_64); break; fi
done

mkdir -p .runs
stage=$(mktemp -d "$here/.runs/compare.XXXXXXXX")
cp "$root/bin/armarc-engine" "$stage/armarc-engine"
cmp "$root/bin/armarc-engine" "$stage/armarc-engine"
mkdir -p "$stage/validation/host/guest" "$stage/validation/host/runner"
cp runner/*.blood "$stage/validation/host/runner"
cp guest/*.blood guest/replay.c "$stage/validation/host/guest"
cp run.sh "$stage"
"$blood" --version > "$stage/compiler.txt"
export CLANG=/usr/bin/clang
common=(-Wall -Wextra -Werror -O2 -ffreestanding -fno-builtin -fno-stack-protector
        -fno-jump-tables -fno-vectorize -fno-slp-vectorize -fno-unroll-loops
        -mmacosx-version-min=15.0)
for game in prism aster; do
    if [[ $game == prism ]]; then
        folder=skyline
        flags=(-DPRISM -std=c11 -fno-asynchronous-unwind-tables -mno-stack-arg-probe)
    else
        folder=aster
        flags=(-DASTER -std=c17)
    fi

    # Both targets must use the exact sources that reproduce the tested PE.
    src="$root/games/$folder"
    dest="$stage/games/$folder"
    mkdir -p "$dest"
    cp "$src/$game.c" "$src/$game.exe" "$src/"*.h "$src/"*.def \
        "$src/verify.txt" "$src/rebuild.sh" "$dest"
    TMPDIR="$stage" "$dest/rebuild.sh" --check >&2
    cp "$dest/$game.exe" "$stage"
    cp "$dest/verify.txt" "$stage/$game.txt"

    for arch in "${arches[@]}"; do
        out="$stage/$game-$arch-build"
        mkdir -p "$out/lib"
        cp "$stage/validation/host/guest/"*.blood "$out"
        isa=(-arch "$arch")
        if [[ $arch == x86_64 ]]; then
            isa+=(-mno-sse -mno-sse2)
            if [[ $game == prism ]]; then isa+=(-mno-mmx); fi
        fi
        "$CLANG" "${common[@]}" "${flags[@]}" "${isa[@]}" \
            -c "$stage/validation/host/guest/replay.c" -o "$out/game.o"
        /usr/bin/ar rcs "$out/lib/libworkload.a" "$out/game.o"
        (cd "$out" && "$blood" build --release --target "$arch-apple-darwin" -o "$stage/$game-$arch") >&2
    done
done
(cd "$stage/validation/host/runner" && "$blood" build --release -o "$stage/compare") >&2
exec "$stage/compare" "$@"
