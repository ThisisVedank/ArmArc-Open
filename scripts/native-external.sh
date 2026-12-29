#!/bin/bash
# Opt-in only. Fetch two pinned upstream releases into an empty private directory.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$(pwd -P)
case "${1:-}" in
    --inspect|--prepare|--run) mode=$1 ;;
    *) echo "Usage: ./scripts/native-external.sh --inspect | --prepare | --run" >&2; exit 2 ;;
esac
[[ $# == 1 ]] || exit 2
fail() { echo "$*" >&2; exit 1; }
engine="$root/bin/armarc-engine"
[[ -x $engine ]] || fail "Build bin/armarc-engine first. See docs/external.md."
# The instruction budget bounds guest work. Also bound the native toolchain
# and host calls on macOS without requiring a third-party timeout utility.
timer=(/usr/bin/perl -e 'alarm 45; exec @ARGV or die "$!"' --)

umask 077
export LC_ALL=C
base="$root/build/third-games"
[[ ! -L "$root/build" && ! -L $base ]] || fail "Refusing a linked build directory."
mkdir -p "$base"
stage=$(mktemp -d "$base/check-XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir "$stage/home" "$stage/cache" "$stage/tmp"
cd "$stage"
clean=(/usr/bin/env -i "HOME=$stage/home" "TMPDIR=$stage/tmp/" PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C)

fetch() {
    local name=$1 url=$2 digest=$3
    curl -q -fsSL --max-time 40 --max-redirs 4 --max-filesize 16384 \
        --proto '=https' --proto-redir '=https' "$url" -o "$name.exe"
    echo "$digest  $name.exe" | shasum -a 256 -c - || fail "Unexpected $name build. No game ran."
}

# Download and verify both files before either is passed to the engine.
fetch guessme https://github.com/FarzanHajian/GuessME/releases/download/v1.0.0/guessme.exe \
    0e82b4d33c9fea1dd68430293d792b23d5b0e66932cb780684433c672945af4e
fetch 2048 https://github.com/nurked/2048-asm/releases/download/v0.7.0/2048.exe \
    3ea51c31e228d7959de859dc08bbf17434096a4cd31e95a4641073aa26268c7e

inspect() {
    local name=$1 imports=$2 status=0
    "${clean[@]}" "$engine" inspect "$stage/$name.exe" > "$name.info" 2>&1 || status=$?
    cat "$name.info"
    grep -Eq "^PE machine=0x0*8664 .* imports=$imports$" "$name.info" || fail "Unexpected $name PE metadata."
    grep -Fqx 'Libraries: kernel32.dll' "$name.info" || fail "Unexpected $name libraries."
    if [[ $status == 4 && $mode == --inspect ]]; then
        echo "$name metadata verified. Engine translation unavailable."
        return
    fi
    [[ $status == 0 ]] || fail "$name inspection failed with status $status."
    grep -Fq 'ArmArc can translate ' "$name.info" || fail "Missing $name translation report."
}
inspect guessme 4
inspect 2048 5
if [[ $mode == --inspect ]]; then
    echo "Verified both pinned AMD64 console releases. No guest code ran."
    exit 0
fi
if [[ $mode == --prepare ]]; then
    # Leave the inspected applications only on an explicit request.
    rm -f guessme.info 2048.info
    rmdir home cache tmp
    trap - EXIT
    echo "Kept the two verified releases in $stage. No guest code ran."
    for name in guessme 2048; do printf '%q play %q\n' "$engine" "$stage/$name.exe"; done
    exit 0
fi

# Win32 receives complete console lines. The second replay is Up, Left, S.
printf '1\n99\n42\nN\n' > guessme.input
printf '\033[A\033[DS' > 2048.input

execute() {
    local name=$1 backend=$2 status=0 out="$1.$2"
    "${timer[@]}" "${clean[@]}" ARMARC_STATS=1 ARMARC_BUDGET=1000000 \
        "ARMARC_NATIVE_CACHE=$stage/cache" "ARMARC_STDIN=$stage/$name.input" \
        ARMARC_TEST_RDRAND=42 ARMARC_TEST_MILLIS=200 \
        "$engine" "$backend" "$stage/$name.exe" </dev/null > "$out" 2> "$out.stats" || status=$?
    # GuessME passes the volatile RCX left by its final stdout write to
    # ExitProcess. A guest status of 1 is expected when stdout is handle 1.
    if ! grep -qx "guest_status=$status" "$out.stats" ||
        ! [[ $status == 0 || ( $name == guessme && $status == 1 ) ]]; then
        tail -12 "$out.stats" >&2
        fail "$name $backend failed with status $status."
    fi
    if [[ $backend == run ]]; then
        grep -Eq '^cache=(hit|miss) ' "$out.stats" || fail "Native translation was not confirmed."
    fi
    printf '%s\n' "$status" > "$out.status"
}
for name in guessme 2048; do
    execute "$name" interpret
    execute "$name" run
    cmp -s "$name.interpret" "$name.run" || fail "$name stdout differs between engines."
    cmp -s "$name.interpret.status" "$name.run.status" || fail "$name exit statuses differ."
    echo "$name matched stdout and guest status $(cat "$name.run.status")"
done

# Check observable game results separately so two identical failures cannot pass.
events=$(grep -Eo 'too LOW\.|too HIGH\.|Congratulations!|Goodby' guessme.run | paste -sd ' ' - || true)
[[ $events == 'too LOW. too HIGH. Congratulations! Goodby' ]] || fail "GuessME did not complete the expected round."
echo "PASS GuessME reported low, high, win and quit."
sed -E $'s/\033\\[[0-9]+m//g' 2048.run | tr -d ' \r' > actual
printf '%s\n' '..2.' '....' '..2.' '....' '-------' \
    '..4.' '....' '..2.' '....' '-------' \
    '4...' '....' '2..2' '....' '-------' > expected
cmp -s expected actual || fail "2048 did not produce the expected three boards."
echo "PASS 2048 merged the starting tiles and moved left before quitting."
