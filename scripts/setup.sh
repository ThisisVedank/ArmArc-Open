#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$(uname -sm)" = "Darwin arm64" ]] || { echo "Requires an Apple Silicon Mac." >&2; exit 1; }
xcrun --find clang >/dev/null
if [[ -x .tools/blood && -s .tools/std-store/sysroot.k2 ]]; then
    .tools/blood --version | grep -F 'blood 0.0.25 '
    exit
fi
if [[ -e .tools ]]; then
    echo 'Incomplete toolchain at .tools. Move the directory aside before retrying.' >&2
    exit 1
fi
stage=$(mktemp -d "$PWD/.setup-XXXXXXXX")
archive=blood-0.0.25-macos-arm64.tar.gz
curl -fLsS --retry 3 "https://github.com/anomalyco/blood/releases/download/v0.0.25/$archive" -o "$stage/$archive"
(
  cd "$stage"
  echo "d480f13c805a11a829297fd5dcc9cb0cef71fbcbbacae87725dd3edaabdbe566  $archive" | shasum -a 256 -c -
  tar -xzf "$archive"
  ./blood --version
)
mv "$stage" .tools
