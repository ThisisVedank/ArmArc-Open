#!/bin/bash
# Compare both backends and the warm cache with the raw Windows output manifest.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/.."
stage=$(mktemp -d "${TMPDIR:-/tmp}/armarc-console.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT

check_run() {
    local mode=$1 rc=0 hex
    shift
    "$@" > "$stage/out" || rc=$?
    hex=$(xxd -p "$stage/out" | tr -d '\n')
    if [[ $rc != "$code" || $hex != "$output" ]]; then
        echo "FAIL $file $mode got $rc/$hex expected $code/$output" >&2
        exit 1
    fi
}

count=0
while IFS=$'\t' read -r file expected output; do
    input="winfixtures/$file"
    code=$expected
    if [[ $expected = fault ]]; then code=124; fi
    if [[ $output = '-' ]]; then output=''; fi
    check_run interpreter ./bin/armarc run "$input"
    rc=0
    value=$(./bin/armarc eval "$input") || rc=$?
    if [[ $expected = fault ]]; then
        [[ $rc = 124 && -z $value ]]
    else
        [[ $rc = 0 && $value = "$code" ]]
    fi
    ./bin/armarc compile "$input" "$stage/$file" > "$stage/report"
    check_run native "$stage/$file/program"
    for event in miss hit; do
        ./bin/armarc cache "$input" "$stage/cache" > "$stage/report"
        [[ $(tail -2 "$stage/report" | head -1) = "$event" ]]
        path=$(tail -1 "$stage/report")
        [[ "$path" = "$stage/cache/"*/program && -f "$path" && ! -L "$path" ]]
        check_run "$event" "$path"
    done
    printf 'PASS  %-24s %s (%d stdout bytes)\n' "$file" "$expected" "$((${#output} / 2))"
    count=$((count + 1))
done < winfixtures/cases.tsv
[[ $count -ge 15 ]]
echo "$count Win64 cases passed on the interpreter, compiler and cache"
