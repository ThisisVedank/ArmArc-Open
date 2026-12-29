#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
./scripts/setup.sh
root=$PWD
mkdir -p build
work=$(mktemp -d "$root/build/ir-XXXXXXXX")
sources=(engine/package.lock validation/ir/*.blood)
for source in engine/*.blood; do
    [[ "$source" == engine/main.blood ]] || sources+=("$source")
done
cp "${sources[@]}" "$work/"
cd "$work"
"$root/.tools/blood" check
"$root/.tools/blood" lint oracle.blood ir_*.blood
"$root/.tools/blood" test -k xlift --release --engine native
"$root/.tools/blood" build --release -o ir-oracle
./ir-oracle "$work/cache" "$@"
