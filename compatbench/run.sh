#!/bin/bash
# Build the Blood harness. The optional Wine payload requires separate opt-in.
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/setup.sh >&2
mkdir -p build/compat-check bin
available=$(df -k build/compat-check | awk 'END {print $4}')
[[ $available =~ ^[0-9]+$ && $available -ge 1048576 ]] ||
    { echo "Provide at least 1 GiB of free space for the benchmark." >&2; exit 1; }
for option in "$@"; do
    if [[ $option == --replay ]]; then
        ./compatbench/replay/build.sh >&2
        break
    fi
done
(cd compat && ../.tools/blood build --release -o ../bin/armarc-compat) >&2
(cd compatbench && ../.tools/blood build --release -o ../bin/armarc-compat-bench) >&2
exec ./bin/armarc-compat-bench "$@"
