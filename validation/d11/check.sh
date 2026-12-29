#!/bin/bash
# Compare exactly the same guest PE on each ArmArc CPU path.
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd -P)
guest="$root/validation/d11/crossing.exe"
oracle="$root/validation/d11/windows.txt"
engine=${1:-"$root/bin/armarc-engine"}
if [[ $# -gt 1 || ! -x $engine || ! -f $engine ]]; then
    echo 'Usage: ./validation/d11/check.sh [path/to/armarc-engine]' >&2
    exit 2
fi
[[ -f $oracle && $(wc -c < "$oracle") -eq 270 ]] || {
    echo 'A 270-byte Windows reference is required in validation/d11/windows.txt.' >&2
    exit 1
}
mkdir -p "$root/build/d11-guest-lab"
stage=$(mktemp -d "$root/build/d11-guest-lab/check.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
export ARMARC_NATIVE_CACHE="$stage/cache" ARMARC_INPUT="" ARMARC_FRAME_LIMIT=0
export ARMARC_MUTE=1 ARMARC_STATS=0 ARMARC_TRACE=0 ARMARC_ASSETS="" ARMARC_CONTROLLER=""
# Derived from the original guest vertex arrays, independently of the CPU paths.
trace_sha=5b34e3eb9c9e62eee7c8c3ba5bb64e42b7ec11545d562bd5c3a2965811fce5e3
trace_line=$'^[0-9]+\t[0-9a-f]{8}$'
for mode in interpret run; do
    "$engine" "$mode" "$guest" --verify > "$stage/$mode.txt"
    cmp "$oracle" "$stage/$mode.txt"
    "$engine" "$mode" "$guest" --verify --warp > "$stage/$mode-warp.txt"
    cmp "$oracle" "$stage/$mode-warp.txt"

    if ! ARMARC_TRACE=1 "$engine" "$mode" "$guest" --demo > "$stage/out" 2> "$stage/err"; then
        cat "$stage/err" >&2
        exit 1
    fi
    grep -Ev "$trace_line" "$stage/err" >&2 || true
    [[ ! -s $stage/out ]] || { echo 'Unexpected output from the demo.' >&2; exit 1; }
    grep -E "$trace_line" "$stage/err" > "$stage/$mode.trace" || {
        echo "Missing $mode frame tags." >&2
        exit 1
    }
    actual=$(shasum -a 256 < "$stage/$mode.trace" | cut -d ' ' -f 1)
    if [[ $actual != "$trace_sha" ]]; then
        echo "Unexpected $mode demo trace. Expected $trace_sha, received $actual." >&2
        exit 1
    fi
done
echo 'Dawn Crossing matched 30 Windows samples and all 180 demo vertex tags on both CPU paths.'
