#!/bin/bash
# The sole guest executed here is the project's own console fixture.
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/build.sh
(cd renderer && ../.tools/blood build -o ../bin/armarc-render)
mkdir -p build
stage=$(mktemp -d "$PWD/build/scene-XXXXXXXX")
./bin/armarc run winfixtures/scene.exe > "$stage/interpreted.trace"
./bin/armarc compile winfixtures/scene.exe "$stage/native"
"$stage/native/program" > "$stage/compiled.trace"
cmp renderer/bands.trace "$stage/interpreted.trace"
cmp "$stage/compiled.trace" "$stage/interpreted.trace"
./bin/armarc-render "$stage/compiled.trace"
echo "Verified the trace from both execution paths. Outputs in $stage"
