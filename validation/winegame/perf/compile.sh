#!/bin/bash
set -euo pipefail
root=$(cd "$(dirname "$0")/../../.." && pwd -P)
out=$1
mkdir "$out/source"
cd "$out/source"
cp "$root"/validation/winegame/verify/save.blood .
cp "$root"/validation/winegame/perf/*.blood .
cat > package.blood <<'PACKAGE'
Package {
    name: "world"
    version: "0.1.0"
    entry: "world.main"
    caps: [.Process, .Fs, .Stdio, .Env]
}
PACKAGE
"$root/.tools/blood" test
"$root/.tools/blood" build --release -o "$out/benchmark"
