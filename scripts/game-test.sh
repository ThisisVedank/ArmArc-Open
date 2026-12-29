#!/bin/bash
# End-to-end checks for the existing engine and the repository's own guests.
# Keep the private directory and all child output, including failed cases.
set -euo pipefail
export LC_ALL=C
umask 077

fail() { printf 'FAIL %s\n' "$*" >&2; exit 1; }
[[ $# == 0 ]] || fail 'Usage: [ARMARC_ENGINE=/path/to/engine] ./scripts/game-test.sh'
engine=${ARMARC_ENGINE:-}
if [[ -n $engine && $engine != /* ]]; then engine="$PWD/$engine"; fi
cd "$(dirname "$0")/.."
root=$(pwd -P)
engine=${engine:-"$root/bin/armarc-engine"}
[[ -f $engine && -x $engine ]] || fail 'Build bin/armarc-engine first or set ARMARC_ENGINE.'
[[ ! -L "$root/build" ]] || fail 'Refusing a linked build directory.'
mkdir -p "$root/build"
stage=$(mktemp -d "$root/build/game-test.XXXXXXXX")
printf 'Game test files in %s\n' "$stage"
cd "$stage"
mkdir -m 700 cache home temp cases prism aster oracle fixtures
cp "$engine" ./engine
cmp "$engine" ./engine
cp "$root/games/skyline/"{prism.exe,verify.txt,input.tsv,input-frames.tsv} prism/
cp "$root/games/aster/"{aster.exe,verify.txt,title.txt,input.tsv,input-frames.tsv} aster/
cp "$root/games/d3d9-oracle/"{oracle.exe,windows.txt} oracle/
cp "$root/winfixtures/"{hello,budget_last,budget_late,bad_address,bad_store,bad_after_write}.exe fixtures/
shasum -a 256 engine prism/* aster/* oracle/* fixtures/* > inputs.sha256
: > empty
printf 'case\texpected\tactual\n' > cases.tsv
count=0

check_sha() {
    local actual
    actual=$(shasum -a 256 "$1")
    [[ ${actual%% *} == "$2" ]] || fail "Unexpected SHA-256 for $1. Got $actual"
}

# Snapshot the engine and fixed inputs before launching any PE. Neither the
# caller's ARMARC_* settings nor its standard input reach guest processes.
check_sha prism/prism.exe 9e3fdec5d7095b9497887e53be3ca3a0911049b191b84165ea474cd9bb3d1135
check_sha aster/aster.exe 88516a99c94ef0911f12eb9e858f9e68b72afbd9c22ffea722b9ca748bf21136
check_sha oracle/oracle.exe c54a794d0c9353ce825741307df0e89049c0af8575b455c185aa5f1ce3a5a98e
check_sha oracle/windows.txt 90a0ea8491ade60363b763a3677d148e2e127c45eb485a802d8e2af27d1c6f9b

run_case() {
    local label=$1 expected=$2 code=0
    shift 2
    local env_args=(-i PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C
        "HOME=$stage/home" "TMPDIR=$stage/temp" "ARMARC_NATIVE_CACHE=$stage/cache")
    while [[ $1 == ARMARC_*=* ]]; do env_args+=("$1"); shift; done
    out="cases/$label.out"
    err="cases/$label.err"
    [[ ! -e $out && ! -e $err ]] || fail "Duplicate case $label"
    /usr/bin/env "${env_args[@]}" "$stage/engine" "$@" </dev/null >"$out" 2>"$err" || code=$?
    printf '%s\t%d\t%d\n' "$label" "$expected" "$code" >> cases.tsv
    if [[ $code != "$expected" ]]; then
        tail -n 6 "$err" >&2
        fail "$label returned $code, expected $expected"
    fi
    count=$((count + 1))
}

# A complete expected stdout and one full diagnostic or an empty stderr.
expect() {
    local name=$1 status=$2 reference=$3 diagnostic=$4
    shift 4
    run_case "$name" "$status" "$@"
    cmp "$reference" "$out" || fail "$name stdout"
    if [[ -z $diagnostic ]]; then
        cmp empty "$err" || fail "$name stderr"
    else
        printf '%s\n' "$diagnostic" | cmp - "$err" || fail "$name diagnostic"
    fi
}

# Verify the miss and hit refer to the same private compiled module.
compile_pair() {
    local label=$1 file=$2 state module
    shift 2
    run_case "$label-miss" 0 "$@" compile "$file"
    cmp empty "$err"
    IFS=' ' read -r state module < "$out"
    [[ $state == miss && $module == "$stage/cache/"*/module.dylib &&
       -s $module && ! -L $module ]] || fail "$label did not compile a private module"
    printf 'miss %s\n' "$module" | cmp - "$out"
    run_case "$label-hit" 0 "$@" compile "$file"
    cmp empty "$err"
    printf 'hit %s\n' "$module" | cmp - "$out"
}

for game in prism aster oracle; do
    compile_pair "$game-default" "$game/$game.exe"
    compile_pair "$game-opt0" "$game/$game.exe" ARMARC_OPT=0
done
# The actual execution path must also consume the prepared native cache.
for game in prism aster; do
    for opt in 0 1; do
        run_case "$game-$opt-reuse" 0 ARMARC_STATS=1 "ARMARC_OPT=$opt" run "$game/$game.exe" --verify
        cmp "$game/verify.txt" "$out"
        head -c 10 "$err" > "$err.cache"
        printf 'cache=hit ' | cmp - "$err.cache"
        tail -n 1 "$err" > "$err.exit"
        printf 'guest_status=0\n' | cmp - "$err.exit"
    done
done
echo 'PASS cold and warm compiles, plus cache reuse during execution'

# Check both the number of complete lines and the 0-based sequence. Rebuild
# the rows to make stray bytes, an extra field or a missing LF fail cmp.
check_trace() {
    local trace=$1 total=$2 index tag n=0
    while IFS=$'\t' read -r index tag; do
        [[ $index == "$n" && $tag =~ ^[0-9a-f]{8}$ ]] || fail "$trace at frame $n"
        printf '%s\t%s\n' "$index" "$tag"
        n=$((n + 1))
    done < "$trace" > "$trace.rows"
    [[ $n == "$total" ]] || fail "$trace had $n frames, expected $total"
    cmp "$trace.rows" "$trace"
}

head -n 1 prism/verify.txt > prism-quick.txt
printf '0\t27\n' > escape.tsv
for route in run interpret opt0; do
    command=("$route")
    if [[ $route == opt0 ]]; then command=(ARMARC_OPT=0 run); fi
    expect "$route-prism-verify" 0 prism/verify.txt '' "${command[@]}" prism/prism.exe --verify
    expect "$route-prism-quick" 0 prism-quick.txt '' "${command[@]}" prism/prism.exe --quick
    run_case "$route-pixels" 0 "${command[@]}" prism/prism.exe --pixels
    cmp empty "$err"
    check_sha "$out" 807fa1a2bcf46682338a08f3fbee113766aa0652c89075984a50a5beae4fb04a
    if [[ $route != run ]]; then cmp cases/run-pixels.out "$out"; fi

    # Aster --logic and --verify print the same digest. Only --verify
    # should present 120 frames. Check the trace separately from the digest.
    expect "$route-aster-logic" 0 aster/verify.txt '' ARMARC_TRACE=1 "${command[@]}" aster/aster.exe --logic
    expect "$route-aster-title" 0 aster/title.txt '' ARMARC_TRACE=1 "${command[@]}" aster/aster.exe --title
    run_case "$route-aster-quick" 0 ARMARC_TRACE=1 "${command[@]}" aster/aster.exe --quick
    cmp aster/title.txt "$out"
    check_trace "$err" 1
    if [[ $route != run ]]; then cmp cases/run-aster-quick.err "$err"; fi
    run_case "$route-aster-verify" 0 ARMARC_TRACE=1 "${command[@]}" aster/aster.exe --verify
    cmp aster/verify.txt "$out"
    check_trace "$err" 120
    if [[ $route != run ]]; then cmp cases/run-aster-verify.err "$err"; fi
    expect "$route-oracle" 0 oracle/windows.txt '' "${command[@]}" oracle/oracle.exe

    # Run each real interactive loop with held-key transitions and no
    # command-line game arguments. Escape ends the replay before another blit.
    for game in prism aster; do
        if [[ $game == prism ]]; then frames=270; points=13; else frames=292; points=14; fi
        [[ $(wc -l < "$game/input-frames.tsv") -eq $points ]] || fail "Expected $points $game checkpoints"
        input="ARMARC_INPUT=$stage/$game/input.tsv"
        run_case "$route-$game-replay" 0 "$input" ARMARC_TRACE=1 "${command[@]}" "$game/$game.exe"
        cmp empty "$out"
        check_trace "$err" "$frames"
        if [[ $route != run ]]; then cmp "cases/run-$game-replay.err" "$err"; fi
        while IFS=$'\t' read -r frame tag; do
            [[ $frame =~ ^[0-9]+$ && $tag =~ ^[0-9a-f]{8}$ ]] || fail "Bad $game checkpoint"
            sed -n "$((frame+1))p" "$err"
        done < "$game/input-frames.tsv" > "$err.selected"
        cmp "$game/input-frames.tsv" "$err.selected"

        # A frame limit stops after presenting the requested frame, while
        # an Escape key on frame zero stops before presenting any frame.
        run_case "$route-$game-limit" 0 "$input" ARMARC_TRACE=1 ARMARC_FRAME_LIMIT=2 "${command[@]}" "$game/$game.exe"
        cmp empty "$out"
        head -n 2 "$game/input-frames.tsv" | cmp - "$err"
        expect "$route-$game-escape" 0 empty '' "ARMARC_INPUT=$stage/escape.tsv" ARMARC_TRACE=1 "${command[@]}" "$game/$game.exe"
    done
    echo "PASS $route checksums, raw pixels, Windows readback, 562 replay frames and early exits"
done

# Capture uses 1-based ordinals. Compare its complete trace prefix with
# the original replay. The first two Prism PPMs have native guest references.
capture() {
    local game=$1 ordinal=$2 target=$3
    run_case "$game-capture-$ordinal" 0 "ARMARC_INPUT=$stage/$game/input.tsv" ARMARC_TRACE=1 \
        capture "$game/$game.exe" "$target" "$ordinal"
    cmp empty "$out"
    head -n "$ordinal" "cases/run-$game-replay.err" | cmp - "$err"
    [[ -s $target && ! -L $target ]] || fail "Missing $target"
}
capture prism 1 prism-title.ppm
capture prism 2 prism-race.ppm
check_sha prism-title.ppm c1420aac0724f991fdeff2db18f4704a197f8531a620b0f30813f1716dcafe08
check_sha prism-race.ppm e87a9f2ee15f9c01ee8262a2dc039236585abf33b5052af944938f90b698955e
capture aster 2 aster-play.ppm
# Flat-color interiors avoid GPU-dependent edge coverage. RGB at (0,0)
# is the score panel. RGB at (33,23) is inside the first shield.
[[ $(wc -c < aster-play.ppm) -eq $((15 + 768*432*3)) ]] || fail 'Aster PPM length'
head -c 18 aster-play.ppm > aster-header.rgb
printf 'P6\n768 432\n255\n\x09\x0e\x24' | cmp - aster-header.rgb
dd if=aster-play.ppm bs=1 skip=$((15 + 3*(23*768+33))) count=3 2>/dev/null > aster-shield.rgb
printf '\x54\xff\xda' | cmp - aster-shield.rgb
expect no-overwrite 2 empty 'Capture destination already exists' capture prism/prism.exe prism-title.ppm 2
check_sha prism-title.ppm c1420aac0724f991fdeff2db18f4704a197f8531a620b0f30813f1716dcafe08
expect zero-frame 2 empty 'Choose a new file and a frame number starting at 1' capture prism/prism.exe zero.ppm 0
expect no-frame 8 prism-quick.txt 'Guest exited before the requested frame' capture prism/prism.exe absent.ppm 1 --quick
[[ ! -e zero.ppm && ! -e absent.ppm ]] || fail 'A failed capture created a file'
echo 'PASS 1-based color captures, existing destination refusal and missing frame errors'

printf 'MZ' > truncated.exe
{ printf 'MZ'; head -c 62 /dev/zero; } > malformed.exe
expect invalid-compile 4 empty 'ArmArc cannot translate this program: Invalid PE signature or COFF header' compile malformed.exe
printf '0\t32,32\n' > duplicate.tsv
printf '0\t-\n0\t27\n' > repeated.tsv
printf 'Hello, ArmArc\n' > hello.txt
printf 'OK\n' > before-fault.txt
printf '!' > marker.txt
limit='ArmArc stopped: Instruction limit at 0x000000014000'
fault='ArmArc stopped: Guest fault at 0x000000014000'
for route in run interpret opt0; do
    command=("$route")
    if [[ $route == opt0 ]]; then command=(ARMARC_OPT=0 run); fi
    expect "$route-truncated" 4 empty 'ArmArc cannot translate this program: Missing or truncated DOS header' "${command[@]}" truncated.exe
    expect "$route-signature" 4 empty 'ArmArc cannot translate this program: Invalid PE signature or COFF header' "${command[@]}" malformed.exe
    expect "$route-bad-budget" 2 empty 'ARMARC_BUDGET must be between 1 and 10000000000' ARMARC_BUDGET=0 "${command[@]}" fixtures/hello.exe
    expect "$route-bad-keys" 2 empty 'Expected unique Win32 keys from 1 to 254, or a dash to release all keys' \
        "ARMARC_INPUT=$stage/duplicate.tsv" "${command[@]}" prism/prism.exe
    expect "$route-bad-order" 2 empty 'Replay frame numbers must be increasing integers from 0 to 999999' \
        "ARMARC_INPUT=$stage/repeated.tsv" "${command[@]}" aster/aster.exe

    expect "$route-prism-budget" 124 empty "${limit}100c" ARMARC_BUDGET=8 "${command[@]}" prism/prism.exe --verify
    expect "$route-aster-budget" 124 empty "${limit}1029" ARMARC_BUDGET=8 "${command[@]}" aster/aster.exe --logic
    # Win64 hello writes on instruction 11 and exits on instruction 17.
    expect "$route-before-write" 124 empty "${limit}102f" ARMARC_BUDGET=10 "${command[@]}" fixtures/hello.exe
    expect "$route-at-write" 124 hello.txt "${limit}1035" ARMARC_BUDGET=11 "${command[@]}" fixtures/hello.exe
    expect "$route-before-exit" 124 hello.txt "${limit}1042" ARMARC_BUDGET=16 "${command[@]}" fixtures/hello.exe
    expect "$route-at-exit" 14 hello.txt '' ARMARC_BUDGET=17 "${command[@]}" fixtures/hello.exe
    expect "$route-last" 124 marker.txt "${limit}1043" ARMARC_BUDGET=1000000 "${command[@]}" fixtures/budget_last.exe
    expect "$route-late" 124 empty "${limit}103e" ARMARC_BUDGET=1000000 "${command[@]}" fixtures/budget_late.exe

    expect "$route-bad-address" 124 empty "${fault}100e, address 0xfffffffffffffffc" "${command[@]}" fixtures/bad_address.exe
    expect "$route-bad-store" 124 empty "${fault}100a, address 0x0000000140002000" "${command[@]}" fixtures/bad_store.exe
    expect "$route-after-write" 124 before-fault.txt "${fault}1037, address 0x0000000000000000" "${command[@]}" fixtures/bad_after_write.exe
    echo "PASS $route invalid inputs, instruction boundaries, guest errors and partial output"
done
shasum -a 256 -c inputs.sha256 > inputs.checked
printf 'PASS %d engine invocations. Results in %s\n' "$count" "$stage"
