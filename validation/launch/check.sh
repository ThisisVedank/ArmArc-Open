#!/bin/bash
# Check the engine contract and the same Play action used by the library.
# No Wine install needed. A loader sentinel sees only the private test prefix.
set -euo pipefail
umask 077
# One Blood store per package. A shared BLOOD_DB silently binds to the first package.
unset BLOOD_DB
if [[ $# != 0 && $# != 2 ]]; then
    echo "Usage: ./validation/launch/check.sh [ARMARC_ENGINE ARMARC_COMPAT]" >&2
    exit 2
fi
root=$(cd "$(dirname "$0")/../.." && pwd -P)
src="$root/validation/launch"
linker=${LLD_LINK:-lld-link}
if [[ -z ${LLD_LINK:-} ]] && ! command -v lld-link >/dev/null && command -v rustc >/dev/null; then
    host=$(rustc -vV | awk '/^host:/ {print $2}')
    linker="$(rustc --print sysroot)/lib/rustlib/$host/bin/gcc-ld/lld-link"
fi
command -v "$linker" >/dev/null || { echo "Set LLD_LINK to LLVM lld-link." >&2; exit 77; }
"$root/scripts/setup.sh"
mkdir -p "$root/build"
stage=$(mktemp -d "$root/build/launch-XXXXXXXX")
echo "Launch regression logs in $stage"
mkdir "$stage/bin" "$stage/library" "$stage/home"
if [[ $# == 2 ]]; then
    cp "$1" "$stage/bin/armarc-engine.real"
    cp "$2" "$stage/bin/armarc-compat.real"
else
    for target in engine compat; do
        (cd "$root/$target" && "$root/.tools/blood" build --release -o "$stage/bin/armarc-$target.real")
    done
fi

cd "$stage"
printf 'LIBRARY KERNEL32.dll\nEXPORTS\n  ExitProcess\n  GetModuleHandleW\n' > kernel32.def
"$linker" /lib /machine:x64 /def:kernel32.def /out:kernel32.lib
for name in null named exit124; do
    "${CLANG:-clang}" --target=x86_64-pc-windows-msvc -c "-DCASE_$name" "$src/guest.S" -o "$name.obj"
    "$linker" /machine:x64 /entry:start /subsystem:console /nodefaultlib /fixed /timestamp:0 "/out:$name.exe" "$name.obj" kernel32.lib
done
cat >loader <<'LOADER'
#!/bin/sh
set -eu
test -n "$WINEPREFIX"
test -z "${ARMARC_LAUNCH_TOKEN:-}${ARMARC_EXPECTED_SHA256:-}"
echo 'entered test loader'
LOADER
chmod 700 loader
export ARMARC_WINE="$stage/loader" ARMARC_PREFIX_ROOT="$stage/prefixes" ARMARC_NATIVE_CACHE="$stage/cache"
unset ARMARC_LAUNCH_TOKEN ARMARC_EXPECTED_SHA256 ARMARC_BUDGET ARMARC_DXMT ARMARC_ASSETS ARMARC_INPUT ARMARC_MOUSE
unset ARMARC_STATS ARMARC_FRAME_LIMIT ARMARC_CONTROLLER ARMARC_STDIN ARMARC_TEST_MILLIS ARMARC_TEST_RDRAND
token=0123456789abcdef0123456789abcdef
first=$(shasum -a 256 null.exe | cut -d' ' -f1)
second=$(shasum -a 256 named.exe | cut -d' ' -f1)

expect_status() {
    local label=$1 expected=$2 code=0
    shift 2
    "$@" >"$label.out" 2>"$label.err" || code=$?
    if [[ $code != "$expected" ]]; then
        echo "$label expected $expected, received $code" >&2
        cat "$label.out" "$label.err" >&2
        exit 1
    fi
}

engine="$stage/bin/armarc-engine.real"
compat="$stage/bin/armarc-compat.real"
for mode in inspect play run; do
    expect_status "$mode-mismatch" 9 env ARMARC_EXPECTED_SHA256="$second" "$engine" "$mode" "$stage/null.exe"
    expect_status "$mode-match" 0 env ARMARC_EXPECTED_SHA256="$first" "$engine" "$mode" "$stage/null.exe"
done
for mode in status run; do
    expect_status "compat-$mode-mismatch" 9 env ARMARC_EXPECTED_SHA256="$second" "$compat" "$mode" "$stage/null.exe"
    [[ ! -e "$ARMARC_PREFIX_ROOT" ]]
done
expect_status compat-status 0 env ARMARC_EXPECTED_SHA256="$first" "$compat" status "$stage/null.exe"
expect_status compat-run 0 env ARMARC_EXPECTED_SHA256="$first" ARMARC_LAUNCH_TOKEN="$token" "$compat" run "$stage/null.exe"
grep -Fxq 'entered test loader' compat-run.out
expect_status named 124 env ARMARC_LAUNCH_TOKEN="$token" "$engine" play "$stage/named.exe"
[[ $(tail -n 1 named.err) == "ARMARC_COMPAT_V1=$token" ]]
grep -Fq GetModuleHandleW named.err
expect_status ordinary 124 env ARMARC_LAUNCH_TOKEN="$token" "$engine" play "$stage/exit124.exe"
expect_status budget 124 env ARMARC_LAUNCH_TOKEN="$token" ARMARC_BUDGET=1 "$engine" play "$stage/null.exe"
grep -Fq 'Instruction limit' budget.err
expect_status no-token 124 "$engine" play "$stage/named.exe"
expect_status bad-token 124 env ARMARC_LAUNCH_TOKEN="invalid" "$engine" play "$stage/named.exe"
if grep -Fq ARMARC_COMPAT_V1= ordinary.err budget.err no-token.err bad-token.err; then
    echo "Unexpected compatibility failure signal." >&2
    exit 1
fi
echo "Engine and compatibility checks passed"

# Record actual process starts outside the library. Only the two Play
# commands contribute to the launch count, not the inspection processes.
for target in engine compat; do
    cat >"bin/armarc-$target" <<'WRAPPER'
#!/bin/sh
set -eu
case "$1" in
    play|run) printf '%s\n' "$1" >> "${0%/*}/../launches" ;;
esac
test -n "${ARMARC_EXPECTED_SHA256:-}"
exec "$0.real" "$@"
WRAPPER
    chmod 700 "bin/armarc-$target"
done

# Script the confirmation and let two hidden trials receive the retry prompt.
# Refuse to run if a launcher change would open a modal dialog instead.
cp "$root"/library/*.blood library/
cp "$src/driver.blood" library/main.blood
grep -Fq 'if !confirm_launch(state)' library/actions.blood
grep -Fq 'if first != .OfferWine || session.hidden' library/actions.blood
sed -i '' -e 's/if !confirm_launch(state)/if !scripted_confirm(state)/' \
    -e 's/if first != .OfferWine || session.hidden/if first != .OfferWine || (session.hidden \&\& !scripted_retry())/' library/actions.blood
(cd library && "$root/.tools/blood" build -o "$stage/bin/armarc-library")
export HOME="$stage/home"
for scenario in swap exit124 named restored new-game cancel accept new-engine lost; do
    case "$scenario" in
        swap|lost|new-game) cp null.exe guest.exe ;;
        restored|cancel|accept) cp named.exe guest.exe ;;
        new-engine)
            cp named.exe guest.exe
            printf '\n# new test build\n' >> bin/armarc-engine
            ;;
        *) cp "$scenario.exe" guest.exe ;;
    esac
    expect_status "library-$scenario" 0 bin/armarc-library "$scenario"
    case "$scenario" in
        swap|exit124|cancel) printf 'play\n' | cmp - launches ;;
        named|accept) printf 'play\nrun\n' | cmp - launches ;;
        *) [[ ! -f launches ]] ;;
    esac
    if [[ -f launches ]]; then mv launches "$scenario.launches"; fi
    echo "Launch case $scenario passed"
done
