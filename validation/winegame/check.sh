#!/bin/bash
# Stock OpenTTD. Graphics mode briefly opens a game window.
set -euo pipefail
umask 077
cd "$(dirname "$0")/../.."
root=$(pwd -P)
case "${1:---run}" in
    --run|--graphics|--inspect) [[ $# -le 1 ]] || exit 2 ;;
    --verify) [[ $# == 2 && "$2" == /* ]] || exit 2 ;;
    *) echo "Usage: $0 [--inspect | --run | --graphics | --verify /absolute/path/to/game]" >&2; exit 2 ;;
esac
[[ ! -L "$root/build" ]] || exit 2
mkdir -p "$root/build"
out=$(mktemp -d "$root/build/winegame-XXXXXXXX")
echo "Evidence in $out"
mode=${1:---run}
if [[ $mode != --inspect ]]; then
    (cd validation/winegame/verify && "$root/.tools/blood" build --release -o "$out/verify")
fi
verify_worlds() {
    "$out/verify" first.sav resumed.sav repeat1.sav control.sav repeat2.sav | tee "$out/result.log"
}
if [[ $mode == --verify ]]; then
    cd "$2"
    verify_worlds
    exit 0
fi

native="$root/bin/armarc-engine"
compat="$root/bin/armarc-compat"
[[ -x $native && -x $compat ]] || { echo "Build ArmArc first." >&2; exit 2; }
export ARMARC_PREFIX_ROOT="$out/prefixes"
export ARMARC_EXPECTED_SHA256=90c82ddd0136088cd705c95cbe3e249dd9455a5a2fc142693286e23b118e0af7
cd "$out"
fetch() {
    curl -qfsSL --proto '=https' --proto-redir '=https' --max-time 120 --max-filesize 16000000 \
        "https://cdn.openttd.org/$1" -o "$2"
    printf '%s  %s\n' "$3" "$2" | shasum -a 256 -c -
}
fetch openttd-releases/16.0/openttd-16.0-windows-win64.zip game.zip \
    db4a41bb5f5c4fa331a4fa0fd3a35222d3c61465351955c67001d701b435038a
fetch opengfx-releases/8.0/opengfx-8.0-all.zip gfx.zip \
    43a0c1dabf39cb865394f3a6cc36d4da5c10ecfaaf55652043104806810903be
unzip -q game.zip
cd openttd-16.0-windows-win64
unzip -q ../gfx.zip -d baseset
cp "$root/validation/winegame/openttd.cfg" .
exe="$PWD/openttd.exe"
printf '%s  openttd.exe\n' "$ARMARC_EXPECTED_SHA256" | shasum -a 256 -c -
{ sw_vers; sysctl -n machdep.cpu.brand_string; date -u; shasum -a 256 "$native" "$compat" openttd.exe; } > "$out/host.txt"
rc=0
"$native" inspect "$exe" > "$out/native.log" 2>&1 || rc=$?
cat "$out/native.log"
echo "native_inspect_exit=$rc" | tee -a "$out/host.txt"
[[ $rc == 4 || $rc == 0 ]] || exit "$rc"
"$compat" status "$exe" | tee "$out/wine.log"
grep -qx 'prefix_state=new' "$out/wine.log"
grep -qx 'architecture=x64' "$out/wine.log"
if [[ $mode == --inspect ]]; then exit 0; fi

prefix=$(sed -n 's/^prefix=//p' "$out/wine.log")
engine=$(sed -n 's/^engine=//p' "$out/wine.log")
server="${engine%/*}/wineserver"
[[ "$prefix" == "$ARMARC_PREFIX_ROOT/"*/wine && ! -e "$prefix" && -x "$server" ]] || exit 1
timer=(/usr/bin/perl -e 'alarm shift; exec @ARGV or die "$!"' --)
# Only stop our fresh Wine server on failure. Preserve saves and logs for inspection.
stop_trial() {
    local rc=$?
    if [[ $rc != 0 && -d "$prefix" && ! -L "$prefix" ]]; then
        /usr/bin/env -i WINEPREFIX="$prefix" HOME="${prefix%/wine}/home" PATH=/usr/bin:/bin \
            "${timer[@]}" 10 "$server" -k || true
    fi
    exit "$rc"
}
trap stop_trial EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trial() {
    local name=$1 ticks=$2
    shift 2
    [[ ! -e save/autosave/exit.sav && ! -e "$name.sav" ]] || exit 1
    echo "Running $name for $ticks ticks"
    "${timer[@]}" 120 "$compat" run "$exe" -c openttd.cfg -X -x -m null -s null \
        -v "null:ticks=$ticks" "$@" > "$out/$name.log" 2>&1
    [[ -s save/autosave/exit.sav && ! -L save/autosave/exit.sav ]] || exit 1
    mv save/autosave/exit.sav "$name.sav"
}
if [[ $mode == --graphics ]]; then
    # Stop shortly after the next load, when the game reaches May 1.
    trial visual 8840 -t 1950 -G 1 -g
    [[ ! -e scripts/game_start.scr && ! -e scripts/stop.scr && ! -e visual.cfg ]] || exit 1
    [[ ! -e screenshot/armarc-screen.bmp && ! -e screenshot/armarc-map.bmp ]] || exit 1
    sed 's/autosave_on_exit = true/autosave_on_exit = false/' openttd.cfg > visual.cfg
    printf 'screenshot_format = bmp\nprefer_sprite_font = true\ngui_scale = 100\nlanguage = "english_US.lng"\n' >> visual.cfg
    cat > scripts/game_start.scr <<'SCRIPT'
screenshot viewport armarc-screen
screenshot normal size 1280 960 armarc-map
schedule on-next-calendar-month scripts/stop.scr
SCRIPT
    printf 'exit\n' > scripts/stop.scr
    echo "Opening the silent OpenTTD GDI window"
    "${timer[@]}" 45 "$compat" run "$exe" -c visual.cfg -X -x -m null -s null \
        -v win32:no_threads -b 32bpp-anim -r 1280x960 -g visual.sav > "$out/graphics.log" 2>&1
    cd screenshot
    "$out/verify" --graphics armarc-screen.bmp armarc-map.bmp | tee "$out/pixels.log"
    shasum -a 256 armarc-screen.bmp armarc-map.bmp | tee "$out/frames.sha256"
    shasum -a 256 -c "$root/validation/winegame/frames.sha256"
    for image in armarc-screen armarc-map; do
        /usr/bin/sips -s format png "$image.bmp" --out "$image.png"
    done
    exit 0
fi
trial first 7500 -t 1950 -G 1201234 -g
trial resumed 500 -g first.sav
trial repeat1 500 -g first.sav
trial control 8000 -t 1950 -G 1201234 -g
trial repeat2 8000 -t 1950 -G 1201234 -g
verify_worlds
