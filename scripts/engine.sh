#!/bin/bash
# Build the native game runner and the optional Wine launcher. Wine itself
# installs only when someone explicitly runs compat-setup.sh.
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/setup.sh
mkdir -p bin build
(cd engine && ../.tools/blood build --release -o ../bin/armarc-engine)
(cd compat && ../.tools/blood build --release -o ../bin/armarc-compat)
