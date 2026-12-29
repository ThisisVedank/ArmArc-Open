#!/bin/bash
# Run the same unmodified 64-bit Windows timedemo in fresh output directories.
set -euo pipefail
umask 077
cd "$(dirname "$0")/../.."
root=$PWD
mode=${1:-}
case "$mode" in
    --inspect) [[ $# == 1 ]] || exit 2 ;;
    --run) [[ $# -le 2 ]] || exit 2 ;;
    --check-result) [[ $# == 3 ]] || exit 2 ;;
    *) echo "Usage: $0 --inspect | --run [native|stock|control|dxmt|all] | --check-result ROUTE DIR" >&2; exit 2 ;;
esac
route=${2:-all}
case "$route" in native|stock|control|dxmt|all) ;; *) echo "Unknown route" >&2; exit 2 ;; esac

mkdir -p build
out=$(mktemp -d "$root/build/independent-XXXXXXXX")
echo "Evidence in $out"
(
    cd validation/independent/verify
    "$root/.tools/blood" build --release -o "$out/verify"
)
if [[ $mode == --check-result ]]; then
    exec "$out/verify" "$route" "$3"
fi
engine=${ARMARC_ENGINE:-"$root/bin/armarc-engine"}
[[ "$engine" == /* && -x "$engine" ]] || { echo "Build ArmArc or provide an absolute ARMARC_ENGINE" >&2; exit 2; }
cxroot=${ARMARC_WINECX_ROOT:-"$root/build/dec28-lab/dxmt"}
stock=${ARMARC_WINE_ROOT:-"$root/.tools/compat/11.23/Wine Devel.app/Contents/Resources/wine"}
support=${ARMARC_WINE_SUPPORT:-"$cxroot/wine/lib"}
[[ -d "$support" ]] || support="$stock/lib"
for path in "$cxroot" "$stock" "$support"; do [[ "$path" == /* ]] || exit 2; done
{ sw_vers; sysctl -n machdep.cpu.brand_string; date -u; shasum -a 256 "$engine"; } >"$out/host.txt"

verify_file() {
    printf '%s  %s\n' "$1" "$2" | shasum -a 256 -c -
}
fetch_release() {
    if [[ -n ${ARMARC_REPLAY_ARCHIVES:-} ]]; then
        cp -c "$ARMARC_REPLAY_ARCHIVES/$1" "$out/$1"
    else
        curl -fsSL --proto '=https' --proto-redir '=https' --retry 2 --max-time 360 \
            "https://github.com/$2/$1" -o "$out/$1"
    fi
    verify_file "$3" "$out/$1"
}
fetch_release fteqw-win64-c781d13.zip fte-team/fteqw/releases/download/2025-09-27 \
    7da75f5f6a64ee8f988507bccb0081d58e119947b3132d583273840c19cc3fa9
fetch_release lite.zip lavenderdotpet/LibreQuake/releases/download/v0.09-beta \
    428e736b2f01d953e09a08c60bee975bdc4a0ac2219e97fa095c8af41754da83
mkdir -p "$out/game/id1"
unzip -p "$out/fteqw-win64-c781d13.zip" fteqw64.exe >"$out/game/fteqw64.exe"
for p in pak0.pak pak1.pak; do unzip -p "$out/lite.zip" "lite/id1/$p" >"$out/game/id1/$p"; done
verify_game() {
    (cd "$1" && shasum -a 256 -c - <<'HASHES'
549b71a70c450252b5ed83748c8ac41a7a8d01280c7810be840c13badc321840  fteqw64.exe
0dd895a425e75d9908025dcfe340f75f5b8166ada68b2d7ee54d8d91d29378ff  id1/pak0.pak
28423c01836341d9e3c6465b407a44ae94e4e29e954544a67739686850e39365  id1/pak1.pak
HASHES
    )
}
verify_game "$out/game"
chmod u+x "$out/game/fteqw64.exe"
inspect=0
"$engine" inspect "$out/game/fteqw64.exe" >"$out/inspect.log" 2>&1 || inspect=$?
cat "$out/inspect.log"
echo "$inspect" >"$out/inspect.status"
# Incompatibility is a valid preflight result. A broken inspector is not.
if [[ $inspect != 0 ]] && ! grep -q '^ArmArc cannot translate this program:' "$out/inspect.log"; then exit 2; fi
if [[ $mode == --inspect ]]; then exit 0; fi

command -v timeout >/dev/null || { echo "GNU timeout is required" >&2; exit 2; }
[[ -x /usr/bin/sandbox-exec ]] || { echo "Cannot apply the offline profile" >&2; exit 2; }
offline='(version 1)(allow default)(deny network* (remote ip "*:*"))'
options=(-stdout -basedir . -quake -nosound -nojoy -window -width 640 -height 480
    -condebug -nohome -nohelp -noupdate -noautoupdate -nolan -noudp -noipx -nomouse -nohttp
    +set vid_renderer d3d11 +set vid_wait 0 +set cl_nopext 1 +set log_readable 1
    +alias f_timedemoend quit +timedemo demo1.dem)
printf '%s\n' "${options[@]}" >"$out/options.txt"

# Accept only opt-in reuse of a disposable lab prefix with a matching marker.
# Never accept arbitrary WINEPREFIX paths or write to the original lab inputs.
private_prefix() {
    local flavor=$1 dir=${ARMARC_REPLAY_PROFILES:-} prefix
    local template="$root/build/dec28-lab/independent/private-$flavor"
    if [[ -n $dir ]]; then
        [[ $dir == "$root/build/independent-games-"* && $(cd "$dir" && pwd -P) == "$dir" ]] || exit 2
        [[ $(dirname "$dir") == "$root/build" && $(cat "$dir/.replay-profiles") == "$dir" ]] || exit 2
        [[ -d "$dir/$flavor" && ! -L "$dir/$flavor" ]] || exit 2
        prefix="$dir/$flavor/pfx"
        [[ -d $prefix && ! -L $prefix && -f "$prefix/system.reg" ]] || exit 2
        printf 'reuse %s\n' "$prefix" >profile
    else
        prefix="$trial/private"
        if [[ ${ARMARC_REPLAY_CLEAN:-0} != 1 && -d $template && ! -L $template ]]; then
            cp -cR "$template" "$prefix" || exit 2
            echo "clone $flavor" >profile
        else
            mkdir "$prefix" || exit 2
            echo fresh >profile
        fi
    fi
    printf '%s\n' "$prefix"
}

launch() (
    name=$1
    trial="$out/$name"
    cp -cR "$out/game" "$trial"
    verify_game "$trial"
    cd "$trial"
    mkdir home
    case "$name" in
        native)
            cmd=(ARMARC_NATIVE_CACHE="$trial/cache" ARMARC_BUDGET=10000000000 ARMARC_STATS=1
                "$engine" play) ;;
        stock) base=$stock; flavor=stock ;;
        control) base="$cxroot/cxdir/wswine.bundle"; flavor=cc ;;
        dxmt) base="$cxroot/cx"; flavor=cx ;;
    esac
    if [[ "$name" != native ]]; then
        if [[ "$name" == stock ]]; then
            verify_file 30b22949b5a438805e3dc80c196fabdfb6cf3e107671de71cc2924292d67b107 "$base/bin/wine"
            verify_file 234eb916f74ad453f50aa688120123d4ddd190b0120b5514ddf6d848ec6716a1 "$base/bin/wineserver"
        else
            (cd "$base" && shasum -a 256 -c "$root/validation/independent/winecx.sha256" &&
                shasum -a 256 -c "$root/validation/independent/$name.sha256")
        fi
        prefix=$(private_prefix "$flavor")
        cmd=(WINEPREFIX="$prefix" WINEDEBUG="-all,err+all,+loaddll"
             WINEDLLOVERRIDES="mscoree,mshtml,winemenubuilder.exe,winedbg="
             MVK_CONFIG_LOG_LEVEL=2 DXMT_LOG_LEVEL=info
             DYLD_LIBRARY_PATH="$support:$support/GStreamer.framework/Libraries" "$base/bin/wine")
    fi
    rc=0
    timeout -k 5 180 /usr/bin/sandbox-exec -p "$offline" /usr/bin/env -i \
        PATH=/usr/bin:/bin:/usr/sbin:/sbin USER="$USER" HOME="$trial/home" \
        "${cmd[@]}" "$trial/fteqw64.exe" "${options[@]}" </dev/null >out 2>err || rc=$?
    echo "$rc" >rc
)
failed=0
for name in native stock control dxmt; do
    if [[ "$route" != all && "$route" != "$name" ]]; then continue; fi
    if [[ "$name" == native && $inspect != 0 ]]; then
        echo "native unsupported at inspection" | tee -a "$out/results.txt"
        failed=1
        continue
    fi
    launch "$name"
    if ! "$out/verify" "$name" "$out/$name" | tee -a "$out/results.txt"; then failed=1; fi
done
exit "$failed"
