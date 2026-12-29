#!/bin/bash
# Exercise only the two repository games in a private temporary directory.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ -x bin/armarc-engine ]] || { echo 'Build with ./scripts/engine.sh first.' >&2; exit 1; }
work=$(mktemp -d /private/tmp/ArmArc-export.XXXXXXXX)
child=
cleanup() {
    if [[ -n $child ]]; then
        kill -KILL "$child" 2>/dev/null || true
        wait "$child" 2>/dev/null || true
    fi
    rm -rf "$work"
}
trap cleanup EXIT
trap 'exit 130' INT TERM HUP
fail() { echo "Export test failed. $*" >&2; exit 1; }

mkdir "$work/Builder" "$work/Source Games" "$work/Moved Apps"
cp bin/armarc-engine "$work/Builder/"
if [[ -f bin/ArmArc.icns ]]; then cp bin/ArmArc.icns "$work/Builder/"; fi
cp games/skyline/prism.exe "$work/Source Games/Prism Test.exe"
cp games/aster/aster.exe "$work/Source Games/Aster Test.exe"
clean=(/usr/bin/env -i "HOME=$HOME" "USER=${USER:-}" "TMPDIR=${TMPDIR:-/private/tmp}"
       PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C ARMARC_STATS=1 ARMARC_MUTE=1 ARMARC_FRAME_LIMIT=3)
builder=("${clean[@]}" "ARMARC_NATIVE_CACHE=$work/Cache" "$work/Builder/armarc-engine")

for title in Prism Aster; do
    src="$work/Source Games/$title Test.exe"
    dest="$work/$title & Friends.app"
    "${builder[@]}" export "$src" "$dest" >"$work/$title.path"
    [[ $(cat "$work/$title.path") == "$dest" ]] || fail "Unexpected destination for $title."
    [[ $(stat -f %Lp "$dest") == 700 ]] || fail "The app is not private."
    cmp "$src" "$dest/Contents/Resources/program.exe"
    plutil -lint "$dest/Contents/Info.plist"
    codesign --verify --deep --strict "$dest"
    mv "$dest" "$work/Moved Apps/$title Moved.app"
done

prism="$work/Moved Apps/Prism Moved.app"
aster="$work/Moved Apps/Aster Moved.app"
# A second export with different input must leave the whole signed bundle intact.
(cd "$prism" && find . -type f -exec shasum -a 256 {} +) > "$work/before.sha256"
ln -s "$work/missing" "$work/Dangling.app"
for occupied in "$prism" "$work/Dangling.app"; do
    rc=0
    "${builder[@]}" export "$work/Source Games/Aster Test.exe" "$occupied" >"$work/duplicate.log" 2>&1 || rc=$?
    if [[ $rc != 5 ]] || ! grep -Fq 'already exists' "$work/duplicate.log"; then
        fail "Accepted $occupied."
    fi
done
[[ -L "$work/Dangling.app" && ! -e "$work/missing" ]] || fail "Followed the dangling link."
(cd "$prism" && shasum -a 256 -c "$work/before.sha256") >/dev/null
mv "$work/Builder" "$work/Builder offline"
mv "$work/Source Games" "$work/Source offline"
mv "$work/Cache" "$work/Cache offline"

# Run the actual launcher directly so its status and PID belong to this test.
# No LaunchServices processes, global kill patterns or installed apps are used.
launch() {
    local app=$1 started=$SECONDS
    (
        cd /private/tmp
        exec "${clean[@]}" ARMARC_NATIVE_CACHE=/invalid ARMARC_OPT=0 ARMARC_AFP=0 \
            "$app/Contents/MacOS/ArmArcGame" --demo
    ) >"$work/guest.out" 2>"$work/guest.err" &
    child=$!
    while kill -0 "$child" 2>/dev/null; do
        (( SECONDS - started < 45 )) || fail "Timed out waiting for $app."
        sleep 0.1
    done
    rc=0
    wait "$child" || rc=$?
    child=
}

for app in "$prism" "$aster"; do
    launch "$app"
    if [[ $rc != 0 || -s "$work/guest.out" ]] ||
        ! grep -q '^cache=embedded ' "$work/guest.err" ||
        ! grep -q ' frames=3 ' "$work/guest.err" ||
        ! grep -q '^guest_status=0$' "$work/guest.err"; then
        cat "$work/guest.err" >&2
        fail "Unexpected game output or status for $app."
    fi
    codesign --verify --deep --strict "$app"
done
echo 'PASS both moved games used embedded code and exited after three frames.'

for resource in Resources/program.exe Frameworks/ArmArc.dylib Resources/ArmArc.txt; do
    broken="$work/Broken ${resource##*/}.app"
    cp -R "$prism" "$broken"
    if [[ $resource == Resources/ArmArc.txt ]]; then
        # A valid local signature alone cannot demonstrate that the manifest
        # belongs to the PE and generated code. Mix two genuine exports.
        cp "$aster/Contents/$resource" "$broken/Contents/$resource"
        codesign --force --sign - --timestamp=none "$broken"
        codesign --verify --deep --strict "$broken"
    else
        printf 'changed' >> "$broken/Contents/$resource"
    fi
    launch "$broken"
    if [[ $rc != 5 || -s "$work/guest.out" ]] || grep -Eq '^(cache=|guest_status=)' "$work/guest.err"; then
        cat "$work/guest.err" >&2
        fail "Accepted damaged $resource or reached guest execution."
    fi
done
echo 'PASS existing destinations survived and altered PE, library and manifest were rejected.'
