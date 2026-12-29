#!/bin/bash
# Integration checks for a previously built ArmArc. Only execute our own fixtures.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/.."
cli=./bin/armarc
[[ -x $cli ]] || { echo 'Run ./scripts/build.sh first.' >&2; exit 1; }
work=$(mktemp -d "${TMPDIR:-/tmp}/armarc-cache-check.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
fail() { echo "Cache test failed: $*" >&2; exit 1; }

# Accept optional build diagnostics before the two-line machine-readable suffix.
read_result() {
    local line
    outcome= program=
    while IFS= read -r line; do
        outcome=$program
        program=$line
    done < "$1"
    [[ $outcome = hit || $outcome = miss ]] || fail "unexpected result in $1"
    [[ $program = "$2/"*/program && -f $program && -x $program && ! -L $program ]] ||
        fail "invalid program path: $program"
}

check_native() {
    local status=0
    "$1" || status=$?
    [[ $status = "$(($2 % 256))" ]] || fail "native result $status for $1, expected low byte of $2"
}

lookup() {
    "$cli" cache "$1" "$2" > "$work/result"
    read_result "$work/result" "$2"
    [[ $outcome = "$3" ]] || fail "$1 expected $3, got $outcome"
    check_native "$program" "$4"
}

# Use a dedicated root per case so duplicate input bytes cannot fake a cold run.
count=0
for corpus in fixtures holdouts; do
    while IFS=$'\t' read -r file expected; do
        input="$corpus/$file"
        root="$work/case $count"
        eval_rc=0
        actual=$("$cli" eval "$input" 2>"$work/eval.err") || eval_rc=$?
        if [[ $expected = reject ]]; then
            "$cli" inspect "$input" > "$work/report"
            grep -Fq 'Inspection only.' "$work/report" || fail "inspection $input"
            cache_rc=0
            "$cli" cache "$input" "$root" > "$work/result" 2>"$work/cache.err" || cache_rc=$?
            [[ $eval_rc = 4 && $cache_rc = 4 && ! -s "$work/result" && ! -e "$root" ]] ||
                fail "unsupported code accepted: $input"
        else
            [[ $expected =~ ^[0-9]+$ ]] || fail "bad manifest entry $file"
            if [[ $expected = 124 ]]; then
                [[ $eval_rc = 124 && -z $actual ]] || fail "fault status for $input"
            else
                [[ $eval_rc = 0 && $actual = "$expected" ]] || fail "interpreter returned $actual for $input"
            fi
            lookup "$input" "$root" miss "$expected"
            original=$program
            lookup "$input" "$root" hit "$expected"
            [[ $program = "$original" ]] || fail "warm result changed path for $input"
        fi
        count=$((count + 1))
        printf 'PASS %-32s %s\n' "$input" "$expected"
    done < "$corpus/cases.tsv"
done

# Two independent writers must agree on one completed entry.
root="$work/race"
"$cli" cache holdouts/gcd.exe "$root" > "$work/first" &
first=$!
"$cli" cache holdouts/gcd.exe "$root" > "$work/second" &
second=$!
first_rc=0
second_rc=0
wait "$first" || first_rc=$?
wait "$second" || second_rc=$?
[[ $first_rc = 0 && $second_rc = 0 ]] || fail "writers returned $first_rc and $second_rc"
read_result "$work/first" "$root"
first_program=$program
first_outcome=$outcome
read_result "$work/second" "$root"
[[ $first_program = "$program" && $first_outcome != "$outcome" ]] || fail "writers disagreed"
check_native "$program" 21
echo "PASS two writers returned the same program with one miss and one hit"

# Damage only a disposable cache copy. Never invoke a stale or damaged program.
damaged=$program
printf 'damaged\n' > "$damaged"
"$cli" cache holdouts/gcd.exe "$root" > "$work/result"
read_result "$work/result" "$root"
[[ $outcome = miss && $program != "$damaged" ]] || fail "damaged cache reused"
check_native "$program" 21
replacement=$program
lookup holdouts/gcd.exe "$root" hit 21
[[ $program = "$replacement" ]] || fail "repaired cache not reusable"
echo "PASS damaged binary rebuilt and reused"

# Bash's time keyword measures the entire lookup + launch, including startup
# and the low-byte comparison. No source file copies are inside this interval.
TIMEFORMAT='%3R'
sample() {
    { time lookup "$input" "$root" "$1" "$2"; } 2>"$work/elapsed" ||
        { cat "$work/elapsed" >&2; fail "timed lookup"; }
    read -r elapsed < "$work/elapsed"
    [[ $elapsed =~ ^[0-9]+\.[0-9]+$ ]] || { cat "$work/elapsed" >&2; fail "timing"; }
}
input="$work/same path.exe"
printf 'trial\tcold_s\twarm_s\tchanged_s\n'
for n in 1 2 3 4 5 6 7; do
    root="$work/timing $n"
    cp holdouts/gcd.exe "$input"
    sample miss 21
    cold=$elapsed
    before=$program
    sample hit 21
    warm=$elapsed
    [[ $program = "$before" ]] || fail "warm result changed path"
    cp holdouts/gcd_update.exe "$input"
    sample miss 2
    [[ $program != "$before" ]] || fail "replacement reused old path"
    printf '%d\t%s\t%s\t%s\n' "$n" "$cold" "$warm" "$elapsed"
    lookup "$input" "$root" hit 2
    cp holdouts/gcd.exe "$input"
    lookup "$input" "$root" hit 21
    [[ $program = "$before" ]] || fail "original key was lost"
done
echo "PASS $count cases, same-path updates and restoration"
