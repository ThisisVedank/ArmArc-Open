#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/build.sh
for package in runtime lab graphics optimizer; do
  (cd "$package"; ../.tools/blood test --release; ../.tools/blood check; ../.tools/blood lint)
done
mkdir -p build
stage=$(mktemp -d "$PWD/build/test-XXXXXXXX")
count=0
while IFS=$'\t' read -r file expected; do
    input="fixtures/$file"
    ./bin/armarc inspect "$input" > "$stage/$file.txt"
    emitted=0
    ./bin/armarc emit "$input" > "$stage/$file.s" || emitted=$?
    status=0
    value=$(./bin/armarc eval "$input") || status=$?
    if [[ "$expected" == reject ]]; then
        [[ $emitted = 4 && $status = 4 && ! -s "$stage/$file.s" ]] || { echo "Expected rejection: $file"; exit 1; }
    else
        [[ $emitted = 0 ]] || { echo "Unexpected rejection: $file"; exit 1; }
        if [[ $expected == 124 ]]; then
            [[ $status == 124 && -z "$value" ]] || { echo "Expected limit: $file"; exit 1; }
        else
            [[ $status == 0 && "$value" = "$expected" ]] || { echo "$file eval: $value (status $status), expected $expected"; exit 1; }
        fi
        xcrun clang -arch arm64 "$stage/$file.s" -o "$stage/$file.native"
        status=0
        "$stage/$file.native" || status=$?
        [[ $status = "$((expected % 256))" ]] || { echo "$file native: $status, expected $expected"; exit 1; }
    fi
    printf 'PASS  %-24s %s\n' "$file" "$expected"
    count=$((count + 1))
done < fixtures/cases.tsv
[[ $count -gt 0 ]]
echo "$count PE cases passed"
./bin/armarc compile fixtures/nested.exe "$stage/compiled output"
rc=0
"$stage/compiled output/program" || rc=$?
[[ $rc = 62 ]]
if ./bin/armarc compile fixtures/nested.exe "$stage/compiled output"; then
    echo "Compiler overwrote an existing output folder" >&2
    exit 1
fi
if ./bin/armarc compile holdouts/byte_order.exe "$stage/rejected"; then exit 1; fi
[[ ! -e "$stage/rejected" ]]
echo 'Native compiler, path handling and rejection checks passed'

./scripts/windows-test.sh
./scripts/cache-test.sh
