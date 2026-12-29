#!/bin/bash
# Run a fixed local guest headlessly. No remote host, camera or input needed.
set -euo pipefail
cd "$(dirname "$0")/../.."
root=$PWD
engine=${ARMARC_ENGINE:-"$root/bin/armarc-engine"}
[[ -f $engine && -x $engine ]] || { echo 'Build bin/armarc-engine or set ARMARC_ENGINE.' >&2; exit 2; }
mkdir -p "$root/build/d3d9-lab"
stage=$(mktemp -d "$root/build/d3d9-lab/check.XXXXXXXX")
mkdir -m 700 "$stage/cache" "$stage/host"
cp "$engine" "$stage/engine"
cp validation/textures/{textures.exe,armarc.txt,windows.txt} "$stage/"
cp validation/textures/compare.blood "$stage/host/"
printf '%s\n' 'Package { name: "texture_check", entry: "texture_check.main", caps: [.Stdio, .Fs] }' > "$stage/host/package.blood"
(
    cd "$stage/host"
    "$root/.tools/blood" check
    "$root/.tools/blood" lint
    "$root/.tools/blood" test --release
    "$root/.tools/blood" build --release -o ../compare
)
cd "$stage"
shasum -a 256 -c <<'HASHES'
684ff3f2517b17d579f6ee05d0630e48283f0f13845fa592f32172f30c7c2b93  textures.exe
7ecdf002c6cedad7cfa924674db26e44dbe516acfdd135717613a63506e2ab28  windows.txt
d6f0abf79ad7781a3835126e50b63b05d21f09044e8341ccc36778f2c3a75dc9  armarc.txt
HASHES
for mode in interpret run; do
    ARMARC_NATIVE_CACHE="$stage/cache" ARMARC_MUTE=1 MTL_DEBUG_LAYER=1 \
        ./engine "$mode" textures.exe > "$mode.txt"
done
./compare
