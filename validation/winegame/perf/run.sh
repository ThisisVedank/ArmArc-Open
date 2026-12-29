#!/bin/bash
# Prepare a fresh, verified copy of each game. Only the Blood driver measures launches.
set -euo pipefail
umask 077
cd "$(dirname "$0")/../../.."
root=$(pwd -P)
[[ -z ${ARMARC_WINE+x} ]] || { echo "Unset ARMARC_WINE for the pinned comparison." >&2; exit 2; }
[[ $# == 0 && $(uname -m) == arm64 && ! -L build ]] || exit 2
mkdir -p build
out=$(mktemp -d "$root/build/openttd-perf-XXXXXXXX")
echo "Evidence in $out"
mkdir "$out/bin"
unset BLOOD_DB
validation/winegame/perf/compile.sh "$out/bin"
compat="$root/bin/armarc-compat"
[[ -x $compat ]] || { echo "Run ./scripts/compat-setup.sh first." >&2; exit 2; }
cd "$out"
fetch() {
    if [[ -n ${ARMARC_GAME_ARCHIVES:-} ]]; then
        cp -c "$ARMARC_GAME_ARCHIVES/$2" "$2"
    else
        curl -qfsSL --proto '=https' --proto-redir '=https' --max-filesize 19000000 --max-time 120 \
            "https://cdn.openttd.org/$1" -o "$2"
    fi
    printf '%s  %s\n' "$3" "$2" | shasum -a 256 -c -
}
fetch openttd-releases/16.0/openttd-16.0-macos-universal.zip mac.zip \
    214bf240a501008261d76172aabfbadff2b766635a5b114ed5646d2309a02d40
fetch openttd-releases/16.0/openttd-16.0-windows-win64.zip game.zip \
    db4a41bb5f5c4fa331a4fa0fd3a35222d3c61465351955c67001d701b435038a
fetch opengfx-releases/8.0/opengfx-8.0-all.zip gfx.zip \
    43a0c1dabf39cb865394f3a6cc36d4da5c10ecfaaf55652043104806810903be
ditto -xk mac.zip mac
mac="$out/mac/OpenTTD.app/Contents/MacOS/openttd"
codesign --verify --deep --strict "$out/mac/OpenTTD.app"
lipo "$mac" -verify_arch arm64
# With -X the language packs must be in the local data directory.
cp -cR mac/OpenTTD.app/Contents/Resources game-mac
unzip -q game.zip
win="$out/openttd-16.0-windows-win64"
mkdir home logs
for dir in game-mac "$win"; do
    cp "$root/validation/winegame/openttd.cfg" "$dir/"
    unzip -q gfx.zip -d "$dir/baseset"
done
export LC_ALL=C ARMARC_PREFIX_ROOT="$out/prefixes"
export ARMARC_EXPECTED_SHA256=90c82ddd0136088cd705c95cbe3e249dd9455a5a2fc142693286e23b118e0af7
"$compat" status "$win/openttd.exe" | tee preflight.log
grep -qx 'prefix_state=new' preflight.log
engine=$(sed -n 's/^engine=//p' preflight.log)
prefix=$(sed -n 's/^prefix=//p' preflight.log)
server="${engine%/*}/wineserver"
[[ $engine == "$root/.tools/compat/11.23/Wine Devel.app/Contents/Resources/wine/bin/wine" ]] || exit 1
[[ $prefix == "$ARMARC_PREFIX_ROOT/"*/wine && ! -e $prefix && -x $server ]] || exit 1
{ sw_vers; sysctl -n machdep.cpu.brand_string; date -u; lipo -archs "$mac"
  shasum -a 256 "$mac" "$win/openttd.exe" "$compat" "$engine" "$server" game-mac/openttd.cfg
} > host.txt
cleanup() {
    local rc=$?
    if [[ $rc != 0 && -d $prefix && ! -L $prefix ]]; then
        /usr/bin/env -i WINEPREFIX="$prefix" HOME="${prefix%/wine}/home" PATH=/usr/bin:/bin \
            /usr/bin/perl -e 'alarm 10; exec @ARGV or die "$!"' -- "$server" -k || true
    fi
    exit "$rc"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
for series in main helper; do
    bin/benchmark "$out" "$compat" "$engine" "$prefix" "$series"
done
bin/benchmark "$out" --verify-saves
bin/benchmark "$out" --summary | tee summary.tsv
