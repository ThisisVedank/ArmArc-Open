#!/bin/bash
# Execute a generated Windows PE through ArmArc's two muted CPU paths.
set -euo pipefail
cd "$(dirname "$0")/../.."
root=$PWD
clang=${CLANG:-clang}
link=${LLD_LINK:-lld-link}
if [[ -z ${LLD_LINK:-} ]] && ! command -v lld-link >/dev/null && command -v rustc >/dev/null; then
    host=$(rustc -vV | awk '/^host:/ {print $2}')
    link="$(rustc --print sysroot)/lib/rustlib/$host/bin/gcc-ld/lld-link"
fi
if ! command -v "$link" >/dev/null; then
    echo "Set LLD_LINK to an LLVM lld-link executable." >&2
    exit 77
fi
./scripts/setup.sh
mkdir -p build/audio-lab
work=$(mktemp -d "$root/build/audio-lab/guest-XXXXXXXX")
trap 'rm -rf "$work"' EXIT
(cd engine && "$root/.tools/blood" build --release -o "$work/engine")
cd "$work"

printf 'LIBRARY kernel32.dll\nEXPORTS\n ExitProcess\n Sleep\n' > kernel32.def
printf 'LIBRARY winmm.dll\nEXPORTS\n' > winmm.def
printf ' %s\n' waveOutGetNumDevs waveOutOpen waveOutPrepareHeader waveOutWrite \
    waveOutGetPosition waveOutPause waveOutRestart waveOutReset waveOutUnprepareHeader waveOutClose >> winmm.def
for dll in kernel32 winmm; do
    "$link" /lib /machine:x64 "/def:$dll.def" "/out:$dll.lib"
done
"$clang" --target=x86_64-pc-windows-msvc -std=c17 -Wall -Wextra -Werror \
    -O2 -ffreestanding -fno-builtin -fno-stack-protector -fno-jump-tables \
    -mno-sse -mno-sse2 -mno-mmx -fno-vectorize -fno-slp-vectorize -fno-unroll-loops \
    -fno-asynchronous-unwind-tables -mno-stack-arg-probe \
    -c "$root/validation/audio/pulse.c" -o pulse.obj
"$link" /machine:x64 /entry:start /subsystem:console /nodefaultlib /fixed /timestamp:0 \
    /out:pulse.exe pulse.obj kernel32.lib winmm.lib

export ARMARC_NATIVE_CACHE="$work/cache" ARMARC_MUTE=1 ARMARC_INPUT= ARMARC_STDIN=
export ARMARC_TEST_MILLIS=0 ARMARC_FRAME_LIMIT=0
./engine interpret pulse.exe
./engine run pulse.exe
echo "WinMM pulse passed on interpreter and ARM64 (muted)"
