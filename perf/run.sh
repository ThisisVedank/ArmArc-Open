#!/bin/bash
# Build the standalone runner only. The engine under measurement must already exist.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ ! -x .tools/blood ]]; then
    echo "Install the repository's local Blood toolchain before running this benchmark." >&2
    exit 2
fi
mkdir -p build
(cd perf && ../.tools/blood build --release -o ../build/armarc-perf) >&2
exec ./build/armarc-perf "$@"
