#!/bin/bash
# Opt-in only. No game, Wine prefix or window capture enters the repository.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$(pwd -P)
case "${1:-}" in
    --run|--frames) mode=$1 ;;
    *) echo "Usage: ./scripts/external-test.sh --run | --frames" >&2; exit 2 ;;
esac
[[ $# == 1 ]] || exit 2
fail() { echo "$*" >&2; exit 1; }
cli="$root/bin/armarc-compat"
[[ -x $cli && -x "$root/bin/armarc" ]] || fail "Run scripts/build.sh and scripts/compat-setup.sh first."
# Replace the timer process with the command so its PID stays the same.
timer=(/usr/bin/perl -e 'alarm shift; exec @ARGV or die "$!"' --)
linker=${LLD_LINK:-lld-link}
if [[ -z ${LLD_LINK:-} ]] && ! command -v lld-link >/dev/null && command -v rustc >/dev/null; then
    host=$(rustc -vV | awk '/^host:/ {print $2}')
    linker="$(rustc --print sysroot)/lib/rustlib/$host/bin/gcc-ld/lld-link"
fi
command -v "$linker" >/dev/null || fail "Set LLD_LINK to the path of LLVM lld-link."
umask 077
[[ ! -L "$root/build" && ! -L "$root/build/external-workloads" ]] || fail "Refusing a linked build directory."
mkdir -p "$root/build/external-workloads"
stage=$(mktemp -d "$root/build/external-workloads/test-XXXXXXXX")
export ARMARC_PREFIX_ROOT="$stage/prefixes"

# Only test-owned child processes receive these environment variables.
private_wine() {
    /usr/bin/env -i HOME="${prefix%/wine}/home" WINEPREFIX="$prefix" \
        WINEDLLOVERRIDES=winemenubuilder.exe=d WINEDEBUG=-all,err+all \
        PATH=/usr/bin:/bin:/usr/sbin:/sbin USER="${USER:-}" LOGNAME="${LOGNAME:-}" \
        "$@"
}
cleanup() {
    local rc=$?
    set +e
    cd "$root" || exit 1
    if [[ ${started:-} = yes && -d $prefix && ! -L $prefix ]]; then
        if [[ $rc != 0 ]]; then
            private_wine "${timer[@]}" 8 "$server" -k >/dev/null 2>&1
        fi
        if ! private_wine "${timer[@]}" 20 "$server" -w; then
            echo "Private Wine server still active. Leaving test files in $stage." >&2
            exit 1
        fi
    fi
    if [[ $rc != 0 ]]; then
        for log in probe.out probe.err game.err; do
            if [[ -s "$stage/$log" ]]; then tail -10 "$stage/$log" >&2; fi
        done
    fi
    rm -rf "$stage" || exit 1
    if [[ $rc == 0 ]]; then echo "PASS Fifteen on the optional Wine path ($mode)"; fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# The probe is a Windows workload. All Mac-side pixel checks use Blood.
clang --target=x86_64-pc-windows-msvc -c -Oz -ffreestanding -fno-builtin \
    -fno-stack-protector -Wall -Wextra -Werror external/fifteen_probe.c -o "$stage/probe.obj"
for lib in kernel32 user32; do
    "$linker" /lib /machine:x64 "/def:external/$lib.def" "/out:$stage/$lib.lib"
done
"$linker" /entry:start /subsystem:console /nodefaultlib /machine:x64 /timestamp:0 \
    "/out:$stage/probe.exe" "$stage/probe.obj" "$stage/kernel32.lib" "$stage/user32.lib"
if [[ $mode = --frames ]]; then
    (cd external/capture && ../../.tools/blood build --release -o "$stage/frame-probe")
    "$stage/frame-probe" || fail "Window capture permission is unavailable. Use --run to verify status and input only."
    touch "$stage/sample-frames"
fi

cd "$stage"
digest=c051b24d009ffdeb0725ab718e67947a9d1936a8cbbfb52ee7cb9a838315f683
url=https://www.chiark.greenend.org.uk/~sgtatham/puzzles/fifteen.exe
curl -q --proto '=https' --max-time 45 --max-filesize 1048576 -fsS "$url" -o fifteen.exe
echo "$digest  fifteen.exe" | shasum -a 256 -c - || fail "Unrecognized upstream build. No program was launched."
file="$stage/fifteen.exe"
"$root/bin/armarc" inspect "$file" > inspection
head -6 inspection
"$cli" status "$file" > preflight
if ! grep -qx 'architecture=x64' preflight || ! grep -qx 'prefix_state=new' preflight; then
    fail "Expected x64 in a fresh Wine prefix."
fi
prefix=$(sed -n 's/^prefix=//p' preflight)
engine=$(sed -n 's/^engine=//p' preflight)
server="${engine%/*}/wineserver"
[[ $prefix == "$ARMARC_PREFIX_ROOT/"*/wine && -x $engine && -x $server ]] || fail "Missing private prefix or Wine tools."
[[ ! -e $prefix ]] || fail "Refusing an existing prefix."

# Wait for the action-specific acknowledgement. Select a window using only
# the verified launcher child PID, executable path and exact game title.
capture() {
    local name=$1 game id
    local i
    for ((i=0; i<500; ++i)); do
        if grep -Fq "frame=$name.ready" probe.out; then break; fi
        kill -0 "$watcher" 2>/dev/null || fail "Probe exited before the $name frame."
        sleep 0.08
    done
    grep -Fq "frame=$name.ready" probe.out || fail "Timed out waiting for $name."
    [[ $(ps -o command= -p "$parent") == "$cli run $file "* ]] || fail "Unexpected launcher process."
    game=$(pgrep -P "$parent")
    [[ $game =~ ^[0-9]+$ ]] || fail "Ambiguous game PID."
    [[ $(ps -o command= -p "$game") == "$file "* ]] || fail "Unexpected game process."
    id=$("$stage/frame-probe" "$game") || fail "No matching visible game window."
    [[ $id =~ ^[1-9][0-9]*$ ]] || fail "Invalid window ID."
    "${timer[@]}" 5 /usr/sbin/screencapture -x -o -l"$id" -t png "$name.png"
    touch "$name.ready"
}

# Fixed game ID. The gap is immediately left of tile 15.
started=yes
"${timer[@]}" 150 "$cli" run "$file" '4x4:1,2,3,4,5,6,7,8,9,10,11,12,13,14,0,15' \
    >game.out 2>game.err &
parent=$!
for ((i=0; i<75; ++i)); do
    [[ -s "$prefix/system.reg" && -s "$prefix/drive_c/windows/system32/kernel32.dll" ]] && break
    kill -0 "$parent" 2>/dev/null || fail "The game exited during Wine startup."
    sleep 1
done
[[ -s "$prefix/system.reg" && -s "$prefix/drive_c/windows/system32/kernel32.dll" ]] || fail "Timed out waiting for the test prefix."
: >probe.out
private_wine "${timer[@]}" 60 "$engine" "$stage/probe.exe" >probe.out 2>probe.err &
watcher=$!
if [[ $mode = --frames ]]; then
    capture start
    capture solved
    capture undo
fi
wait "$watcher" || fail "The Windows gameplay probe failed."
wait "$parent" || fail "The game exited with a nonzero status."
grep -Fqx 'Verified one move, completion, undo and close.' probe.out || fail "Missing verification record."
cat probe.out
if [[ $mode = --frames ]]; then
    ./frame-probe verify || {
        case $? in
            6) fail "Could not read the three game images in the expected pixel format." ;;
            7) fail "macOS resized the game during capture. Keep the same window layout and retry." ;;
            8) fail "The tile region did not change and return to its original appearance." ;;
            *) fail "The frame comparison could not complete." ;;
        esac
    }
fi
