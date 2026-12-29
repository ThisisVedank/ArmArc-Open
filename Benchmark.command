#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
./scripts/setup.sh
root="$PWD"
export BLOOD_CPU=native
blood="$root/.tools/blood"
out=$(mktemp -d "$root/run-XXXXXXXX")
echo "Saving results in $out"
{ "$blood" --version; sysctl -n machdep.cpu.brand_string; sw_vers; date -u; } | tee "$out/host.txt"
for pkg in optimizer runtime lab graphics; do
  cd "$root/$pkg"
  "$blood" test
  "$blood" check
  "$blood" lint
  "$blood" build -o "$out/$pkg"
  if [[ "$pkg" = runtime ]]; then
    "$out/runtime" eval "$root/fixtures/loop.exe"
  else
    "$out/$pkg"
  fi
  if [[ "$pkg" = lab ]]; then
    "$out/lab" emit > "$out/verify.s"
    xcrun clang -arch arm64 "$out/verify.s" -o "$out/verify"
    "$out/verify"
    echo 'Direct and folded ARM64 code passed the native result check.'
  fi
  "$blood" bench --samples 15 --warmup-ms 100 --min-ms 100 | tee "$out/$pkg.txt"
done
