#!/bin/bash
# Stage the engine and the existing Win64 QPC fixture. Blood owns the trials.
set -euo pipefail
usage="Usage: ./validation/presentation/run.sh /path/to/armarc-engine [--smoke | --pairs EVEN_COUNT_2_TO_24] or --stratify raw.tsv"
if [[ ${1:-} == --help ]]; then echo "$usage"; exit 0; fi
if [[ $# == 2 && $1 == --stratify ]]; then
    root=$(cd "$(dirname "$0")/../.." && pwd -P)
    mkdir -p "$root/build"
    analysis=$(mktemp -d "$root/build/presentation-analysis-XXXXXXXX")
    export BLOOD_DB
    BLOOD_DB=$(mktemp -d -t armarc-analysis)
    (cd "$root/validation/presentation" && "$root/.tools/blood" build --frozen --release -o "$analysis/runner") >&2
    exec "$analysis/runner" --stratify "$2"
fi
if [[ $# -lt 1 || ! -f $1 || ! -x $1 ]]; then echo "$usage" >&2; exit 2; fi
engine="$(cd "$(dirname "$1")" && pwd -P)/$(basename "$1")"
shift
cd "$(dirname "$0")/../.."
root=$(pwd -P)
blood="$root/.tools/blood"
[[ $(uname -sm) == 'Darwin arm64' && -x $blood ]] ||
    { echo "Requires Apple Silicon and the local Blood toolchain." >&2; exit 2; }
umask 077
unset BLOOD_DAEMON
[[ ! -L build ]] || { echo "Use a build directory without symlinks." >&2; exit 2; }
mkdir -p build
base=$(mktemp -d "$root/build/presentation-XXXXXXXX")
echo "Benchmark directory $base" >&2
mkdir "$base/guest" "$base/logs" "$base/src"
cp "$engine" "$base/armarc-engine"
cp games/aster/{*.h,d3d9.def,user32.def,rebuild.sh} validation/presentation/guest/* "$base/guest/"
cp validation/presentation/*.blood "$base/src/"
export BLOOD_DB
BLOOD_DB=$(mktemp -d -t armarc-present)
echo "$BLOOD_DB" > "$base/store.txt"
{
    /usr/bin/sw_vers
    /usr/sbin/sysctl machdep.cpu.brand_string hw.memsize hw.logicalcpu
    /usr/bin/pmset -g batt
    "$blood" --version
    "${CLANG:-clang}" --version
} > "$base/host.txt"
grep -Fq 'blood 0.0.25 ' "$base/host.txt" || { echo "Requires Blood 0.0.25." >&2; exit 2; }
bash "$base/guest/rebuild.sh"
bash "$base/guest/rebuild.sh" --check
(cd "$base/src" && "$blood" build --frozen --release -o "$base/runner") >&2
exec "$base/runner" "$@"
