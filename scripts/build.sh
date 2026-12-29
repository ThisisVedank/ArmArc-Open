#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/setup.sh
mkdir -p bin
(cd runtime && ../.tools/blood build -o ../bin/armarc)
