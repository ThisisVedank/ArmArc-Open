#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/test.sh
for package in desktop metal renderer metalfx; do
  (cd "$package"; ../.tools/blood test --engine native; ../.tools/blood check; ../.tools/blood lint)
done
./scripts/desktop.sh
(cd metal && ../.tools/blood build -o ../bin/metal-probe)
MTL_DEBUG_LAYER=1 ./bin/metal-probe
(cd metalfx && ../.tools/blood build -o ../bin/metalfx-probe)
MTL_DEBUG_LAYER=1 ./scripts/scene.sh
MTL_DEBUG_LAYER=1 ./bin/armarc-render
MTL_DEBUG_LAYER=1 ./bin/armarc-render renderer/overlap.trace
MTL_DEBUG_LAYER=1 ./bin/metalfx-probe
