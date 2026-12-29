#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ $# -gt 1 || ( $# -eq 1 && "$1" != "--test-export" ) ]]; then
    echo "Usage: ./scripts/library.sh [--test-export]" >&2
    exit 2
fi
./scripts/setup.sh
mkdir -p bin build
(cd library && ../.tools/blood build --release -o ../bin/armarc-library)
./bin/armarc-library --validate
# Blood draws each size independently. iconutil assembles the macOS container.
icons="$PWD/build/ArmArc.iconset"
mkdir -p "$icons"
./bin/armarc-library --iconset "$icons"
/usr/bin/iconutil -c icns -o bin/ArmArc.icns "$icons"

if [[ ${1:-} == --test-export ]]; then
    # Exercise the real native engine with no Wine helper, an empty library
    # and a separate native cache. Each invocation preserves its own result.
    [[ -x bin/armarc-engine ]] || ./scripts/engine.sh
    lab=$(mktemp -d "$PWD/build/library-export-XXXXXXXX")
    echo "Testing export in $lab"
    mkdir -p "$lab/bin" "$lab/home"
    cp bin/armarc-engine bin/ArmArc.icns "$lab/bin/"
    source_exe="$lab/Imported Demo ; (Trial).exe"
    app="$lab/Local Game's (Trial) ; Æ.app"
    cp games/skyline/prism.exe "$source_exe"
    (
        cd library
        HOME="$lab/home" ARMARC_NATIVE_CACHE="$lab/cache" ARMARC_LIBRARY_EXPORT_ROOT="$lab" \
            BLOOD_NO_VERDICT_CACHE=1 ../.tools/blood test --engine native --show-output -k "export integration"
    )
    /usr/bin/codesign --verify --deep --strict "$app"
    cmp "$source_exe" "$app/Contents/Resources/program.exe"
    echo "Verified exported app and embedded EXE at $app"
fi
