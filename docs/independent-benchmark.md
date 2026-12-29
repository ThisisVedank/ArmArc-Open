# LibreQuake on Windows x64

The [driver](../validation/independent/check.sh) runs the unmodified [FTEQW Windows x64 build c781d13](https://github.com/fte-team/fteqw/releases/tag/2025-09-27) with [LibreQuake Lite 0.09-beta](https://github.com/lavenderdotpet/LibreQuake/releases/tag/v0.09-beta). This is an independent 3D first-person game. The game data, engine and replay are freely available. The test uses no commercial Quake data. The timedemo comes from the original game archive.

## First pass on the M4 Pro

On 28 December 2026, macOS 26.5.1, both WineCX configurations completed the same 4,528-frame replay. ArmArc still has no native timing for this title.

| Route | Direct3D 11 feature level | Replay time | Game-reported frames/s | Decision |
| --- | --- | ---: | ---: | --- |
| ArmArc | Unknown | | | Inspection rejected Windows thread-local storage initialization and callbacks. The executable has 393 imports. |
| Wine Devel 11.23 | 9_3 | | | The game completed its replay, but Wine logged GL_INVALID_FRAMEBUFFER_OPERATION during a clear. Exclude the result. |
| WineCX 24.0.7, WineD3D on Vulkan | 9_3 | 38.2 s | 118.6 | Passed the replay checks. MoltenVK logged a buffer robustness warning. |
| Same WineCX, DXMT 0.81 | 11_0 | 38.1 s | 118.9 | Passed the replay checks. Winemetal stayed loaded. |

These are single observations from the initial calibration, ordered control then DXMT. Both rates are close to the 120 Hz display limit. They provide no reliable performance ranking. An earlier DXMT pilot reached the map and stopped at the 40-second timeout before completing the replay. The control and DXMT trials above each had a 70-second limit. The driver allows 180 seconds including Wine startup. No rate is assigned to a failed or incomplete test.

## Two follow-up pairs

Both configurations completed two more 4,528-frame replays with the same input hashes. Each launch used fresh game files and its own configuration's existing private prefix. The following rates come from FTE's internal timer.

| Trial | First route | WineD3D on Vulkan | DXMT |
| --- | --- | ---: | ---: |
| Calibration | WineD3D | 118.6 | 118.9 |
| Repeat 1 | DXMT | 298.3 | 377.3 |
| Repeat 2 | WineD3D | 119.6 | 119.6 |

Both routes changed speed substantially across trials. The driver records renderer identity but has no per-frame window visibility data for Wine. We cannot separate presentation conditions, run order and renderer behavior. The two routes also negotiated different feature levels. These data support completion of the replay on both configurations. They do not establish a speed ranking.

ArmArc inspection again rejected TLS initialization and callbacks. Stock Wine again reported a framebuffer error on clear, so both routes remain unscored. See the [individual observations](results/m4-pro/integration/librequake.tsv).

### What the gate checks

* The driver downloads only the pinned archives. It checks the SHA-256 of each archive, executable and PAK file before launching a guest. The game runs in a fresh directory with the network profile applied, sound disabled and a 640 by 480 window.
* FTE requests Direct3D 11 and runs `timedemo demo1.dem` on the map Baseless Base Banter. FTE's [timedemo code](https://github.com/fte-team/fteqw/blob/c781d13/engine/client/cl_demo.c#L3294-L3368) uses its internal clock and [resets the start time when playback is active](https://github.com/fte-team/fteqw/blob/c781d13/engine/client/cl_demo.c#L573-L586). The game exits through its own `f_timedemoend` trigger. Process launch and engine startup fall outside the recorded time.
* The [Blood verifier](../validation/independent/verify/main.blood) requires a successful exit, the pinned FTE build, API, feature level, window size, game version, replay name, recorded server CRC, map name and exactly 4,528 timed frames in order. It checks that the reported time and rate agree with the frame count after rounding. It rejects renderer changes, repeated summaries, incomplete runs and known framebuffer errors.
* The Wine routes also require the actual loader trace. The control must identify WineD3D and its Vulkan renderer. DXMT must load Winemetal, negotiate 11_0 and keep Winemetal loaded. The stock route uses the pinned WineD3D build. The native route first requires successful ArmArc inspection, then a translated run with frame diagnostics and D3D11 level 11_0.
* A pass verifies replay progression through the expected renderer. It does not verify the color of each frame, count physical scanouts or measure input latency. Keep routes with different feature levels separate. The WineCX results apply to the Sikarugir build. We did not test the retail CrossOver app.

## Running the test

Use an Apple Silicon Mac, Rosetta, GNU `timeout`, the pinned Blood compiler and an absolute path to an ArmArc engine build. From the project root, run the following. The first command verifies the inputs and inspects the guest without starting it. Set `ARMARC_REPLAY_ARCHIVES` to an absolute directory containing `fteqw-win64-c781d13.zip` and `lite.zip` for offline reuse.

```sh
export ARMARC_ENGINE="$PWD/bin/armarc-engine"
validation/independent/check.sh --inspect
validation/independent/check.sh --run native
validation/independent/check.sh --run stock
validation/independent/check.sh --run control
validation/independent/check.sh --run dxmt
```

The optional `--run all` runs all four checks in order. It returns a nonzero exit code if any route fails or cannot run. Every invocation uses a new directory under `build/`. For each executed route retain `rc`, `err` and `fte/qconsole.log`. The top-level directory holds the exact options, engine hash, inspection output and results. Verify an existing observation without downloading or launching anything with `validation/independent/check.sh --check-result dxmt /absolute/path/to/dxmt`. Substitute the matching route name and directory when checking a different route.

The driver applies a macOS sandbox profile to the process tree to block outbound IP networking. It uses a private HOME and Wine prefix and disables update checks. This setup still permits local file access. Use only trusted game content.

### Wine configuration

Install the project's Wine Devel 11.23 via [compat-setup.sh](../scripts/compat-setup.sh). The stock loader lives under `.tools/compat/11.23/Wine Devel.app/Contents/Resources/wine`. Set `ARMARC_WINE_ROOT` to select a different path to the same build. The script checks all loader pins and the WineCX driver and graphics pins in [validation/independent](../validation/independent).

For the two WineCX routes use the [Sikarugir WineCX archive](https://github.com/Sikarugir-App/Engines/releases/tag/v1.0) and [DXMT 0.81](https://github.com/3Shain/dxmt/releases/tag/v0.81). The archive file name ends in `_7` and the internal version string reads `WineCX 24.0.7 (revision 6)`. The control uses the extracted loader and original graphics libraries. A private APFS clone receives the four 64-bit DXMT files. Make the clone before starting either profile. With both archives in the same directory, set `archive_dir` to that absolute path and run from the project root.

```sh
set -eu
mkdir -p build
export ARMARC_WINECX_ROOT="$(mktemp -d "$PWD/build/winecx-XXXXXXXX")"
(
    cd "$archive_dir"
    shasum -a 256 -c - <<'SUMS'
203f9e9fd6c2cc77e6525d798a434ced326145db34a356355e05659d3445fd1c  WS12WineCX24.0.7_7.tar.xz
476e59eccd974c3dc74510ea8a9d8d923684414ff1a67c3c76d919cc05eccbe3  dxmt-v0.81.tar.gz
SUMS
    cd "$ARMARC_WINECX_ROOT"
    mkdir cxdir
    tar -xf "$archive_dir/WS12WineCX24.0.7_7.tar.xz" -C cxdir
    tar -xf "$archive_dir/dxmt-v0.81.tar.gz"
    cp -cR cxdir/wswine.bundle cx
    for dll in d3d11.dll dxgi.dll winemetal.dll; do
        cp "v0.81/x86_64-windows/$dll" cx/lib/wine/x86_64-windows/
    done
    cp v0.81/x86_64-unix/winemetal.so cx/lib/wine/x86_64-unix/
)
export ARMARC_REPLAY_CLEAN=1
```

The original experiment used `build/dec28-lab/dxmt` as the WineCX root. Both WineCX loaders use the same support library path to supply libinotify. If the local lab copy at `wine/lib` is absent the driver selects the pinned Wine Devel library directory. Set `ARMARC_WINE_SUPPORT` for a different absolute support library path.

By default the driver makes private APFS copies of the original lab's test profiles when available. On a clean checkout or with `ARMARC_REPLAY_CLEAN=1` it creates fresh prefixes. Cold Wine profile setup can affect wall time. For repeated trials, `ARMARC_REPLAY_PROFILES` optionally selects a dedicated local lab directory matching `build/independent-games-*`. A reusable directory must contain its own physical absolute path in `.replay-profiles` and separate initialized test prefixes at `stock/pfx`, `cc/pfx` and `cx/pfx`. Reuse modifies those private prefixes. Run only one trial at a time. Never use a personal prefix.
