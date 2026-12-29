#!/bin/bash
# Build immutable, private inputs. The Blood runner validates and times each process.
set -euo pipefail
cd "$(dirname "$0")/../.."
root=$(pwd -P)
blood="$root/.tools/blood"
usage="Usage: ./validation/revisions/run.sh [--trials 2..100]"
if [[ $# == 1 && $1 == --help ]]; then echo "$usage"; exit 0; fi
if [[ $# != 0 && ( $# != 2 || ${1-} != --trials || ! ${2-} =~ ^([2-9]|[1-9][0-9]|100)$ ) ]]; then
    echo "$usage" >&2
    exit 2
fi
[[ $(uname -sm) == 'Darwin arm64' && -x $blood ]] ||
    { echo "Requires Apple Silicon and the local Blood 0.0.25 toolchain." >&2; exit 2; }
umask 077
export LC_ALL=C BLOOD_CPU=native GIT_NO_LAZY_FETCH=1 GIT_OPTIONAL_LOCKS=0 GIT_TERMINAL_PROMPT=0
unset BLOOD_DAEMON
initial=a78e330dd17733cd00209e21a37be0e6aeec71ae
region=cee871025d6b253ad917c750673036dcf999535c
tip=$(git -c protocol.allow=never rev-parse --verify HEAD)
for revision in "$initial" "$region"; do
    git -c protocol.allow=never cat-file -e "$revision^{commit}" ||
        { echo "Missing local revision $revision. This benchmark never fetches history." >&2; exit 2; }
done
[[ ! -L build ]] || { echo "Use a local build directory without symlinks." >&2; exit 2; }
mkdir -p build
available=$(df -k build | awk 'END {print $4}')
[[ $available =~ ^[0-9]+$ && $available -ge 524288 ]] ||
    { echo "Provide at least 512 MiB of free space." >&2; exit 2; }
base=$(mktemp -d "$root/build/revisions-XXXXXXXX")
echo "Benchmark directory $base" >&2
mkdir "$base/bin" "$base/guests" "$base/logs" "$base/src"
{
    /usr/bin/sw_vers
    /usr/sbin/sysctl machdep.cpu.brand_string hw.memsize hw.logicalcpu
    "$blood" --version
    /usr/bin/xcrun clang --no-default-config --version
    /usr/bin/xcrun --show-sdk-build-version
    echo "BLOOD_CPU=native build=release locked=--frozen"
} > "$base/host.txt"
grep -Fq 'blood 0.0.25 ' "$base/host.txt" || { echo "Requires Blood 0.0.25." >&2; exit 2; }

# Both old revisions are read directly from local Git objects. Snapshot the
# working sources too, including new Blood files being developed outside Git.
source_hashes() (
    cd "$1"
    /usr/bin/shasum -a 256 ./*.blood package.lock
)
take_history() {
    mkdir "$base/src/$1"
    git -c protocol.allow=never archive --format=tar "$2" engine | /usr/bin/tar -xf - -C "$base/src/$1"
}
take_history initial "$initial"
take_history region "$region"
mkdir -p "$base/src/current/engine"
source_hashes engine > "$base/current-before.sha256"
cp engine/*.blood engine/package.lock "$base/src/current/engine/"
source_hashes "$base/src/current/engine" > "$base/current-copy.sha256"
source_hashes engine | cmp "$base/current-copy.sha256" -
cmp "$base/current-before.sha256" "$base/current-copy.sha256" ||
    { echo "Engine sources changed during the snapshot. Retry on a stable tree." >&2; exit 2; }

# Rebuild the long guest in the snapshot, without replacing another benchmark's PE.
mkdir -p "$base/compatbench/replay" "$base/games/skyline"
cp compatbench/replay/build.sh compatbench/replay/replay.c "$base/compatbench/replay/"
cp games/skyline/*.h games/skyline/*.def games/skyline/prism.c "$base/games/skyline/"
cp games/skyline/prism.exe games/aster/aster.exe "$base/guests/"
"$base/compatbench/replay/build.sh" >&2
cp "$base/build/compat-check/prism-replay.exe" "$base/guests/"

printf 'revision\tsource\tbase_commit\tmanifest_sha256\n' > "$base/snapshots.tsv"
for name in initial region current; do
    case "$name" in
        initial) revision=$initial; kind=archive ;;
        region) revision=$region; kind=archive ;;
        current) revision=$tip; kind=working-copy ;;
    esac
    package="$base/src/$name/engine"
    source_hashes "$package" > "$base/$name.sha256"
    checksum=$(/usr/bin/shasum -a 256 "$base/$name.sha256" | cut -d' ' -f1)
    printf '%s\t%s\t%s\t%s\n' "$name" "$kind" "$revision" "$checksum" >> "$base/snapshots.tsv"
    echo "Building $name ($kind ${revision:0:7})" >&2
    (cd "$package" && "$blood" build --frozen --release -o "$base/bin/$name") \
        > "$base/logs/build-$name.txt" 2>&1 || { tail -30 "$base/logs/build-$name.txt" >&2; exit 1; }
    source_hashes "$package" | cmp "$base/$name.sha256" -
done
(cd validation/revisions && "$blood" build --frozen --release -o "$base/bin/revisions") >&2
exec "$base/bin/revisions" --trials "${2:-12}"
