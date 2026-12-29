# OpenTTD 16.0 on one M4 Pro

**The native Mac build finished first in every pair.** For 480,000 simulation ticks, the median elapsed time was 3.056 seconds on the native port and 14.849 seconds for Windows through ArmArc's Wine helper. The median paired time ratio was 4.91×. This one-game test measures a headless simulation and launch costs. It provides no FPS, input latency or ArmArc compiler measurements.

| Work | Native Mac median | ArmArc via Wine median | Median paired Wine/Mac time | Paired range |
|---|---:|---:|---:|---:|
| 8,000 ticks | 0.259 s | 4.210 s | 16.61× | 9.90–18.71× |
| 480,000 ticks | 3.056 s | 14.849 s | 4.91× | 3.68–6.12× |
| Additional 472,000 ticks, estimated | 2.838 s | 10.994 s | 3.87× | 2.50–5.21× |

The short runs show a large cost for starting Windows processes in this configuration. The extra simulation also took longer, about 23.3 µs per tick through Wine versus 6.0 µs on the native port. This comparison combines CPU architecture, translation, operating system, platform code and build settings. It cannot identify which component accounts for the gap.

### Measured seconds per round

| Round | Mac short | Helper short | Mac long | Helper long |
|---:|---:|---:|---:|---:|
| 1 | 0.209 | 3.776 | 3.098 | 14.943 |
| 2 | 0.209 | 3.917 | 2.996 | 14.739 |
| 3 | 0.457 | 4.522 | 2.960 | 16.302 |
| 4 | 0.343 | 5.530 | 3.976 | 14.616 |
| 5 | 0.243 | 4.149 | 3.175 | 19.434 |
| 6 | 0.276 | 4.272 | 3.014 | 14.755 |

### Direct Wine and the helper

The four extra 8,000-tick pairs below are in seconds. Direct Wine was slower in each pair. The median paired difference was 0.629 s in the helper's favor, with individual differences from 0.255 s to 8.960 s. We kept the 13.235 s launch in the sample. Four noisy pairs give us no reliable estimate of small launcher costs. Both routes run the same Windows executable on the same Wine engine.

| Round | Direct Wine | ArmArc via Wine |
|---:|---:|---:|
| 1 | 6.348 | 5.644 |
| 2 | 5.363 | 4.809 |
| 3 | 4.430 | 4.175 |
| 4 | 13.235 | 4.276 |

The [main observations](../validation/winegame/perf/results/main.tsv), [direct comparisons](../validation/winegame/perf/results/helper.tsv) and [summary](../validation/winegame/perf/results/summary.tsv) contain timing and verification data only. Times in these tables are rounded for display. The summary stores nanoseconds and ratios in thousandths. Its delta column subtracts the baseline from the helper time within each pair and reports the median.


## What was timed

The [driver](../validation/winegame/perf/run.sh) compares the official [Apple Silicon and Windows x64 releases](https://www.openttd.org/downloads/openttd-releases/latest) on the same Mac. It checks the pinned ZIP hashes and the Mac signature and launches the universal Mac executable with `/usr/bin/arch -arm64`. The Windows version runs through `armarc-compat`, Wine Devel 11.23 and Rosetta. ArmArc's own translator cannot run this game yet. See [the Windows and Mac compatibility checks](winegame.md).

The trial ran on December 29, 2026, on an M4 Pro with macOS 26.5.1 (25F80). Both games used [the same config](../validation/winegame/openttd.cfg), OpenGFX 8.0, local resources only, a new 256 by 256 world in 1950 with seed 1201234, the null video driver and no sound or music. There were no player inputs. The native port needed its language files alongside the config for local-only mode, so the setup script copies the bundle's resources into a private data directory without changing the signed app.

The [Blood timer](../validation/winegame/perf/timing.blood) measures elapsed time from launching a process through its exit. This includes startup, world generation, simulation and an uncompressed save. A separate step validates the world and waits for that prefix's Wine server to finish before the next launch. All Windows trials use one initialized private prefix. They start new Wine processes each time. Round zero warms the file caches and both programs. We exclude it from all results.

Six rounds compare 8,000 and 480,000 ticks. The Mac goes first on odd rounds, Wine on even rounds. Rounds 3 and 4 run the longer trial first. The [summary](../validation/winegame/perf/summary.blood) subtracts the shorter time from the longer one within each round and route. This estimates the time for the additional 472,000 ticks. Startup jitter, simulation changes over time and differences in serialization work still affect it. Each ratio is the median of individual paired ratios.

Four additional pairs compare short launches via direct Wine and the ArmArc helper. They use the same loader, game folder, working directory, prefix, environment allowlist, arguments and exit checks. Direct Wine goes first in two pairs. This isolates the observable effect of the helper, including its checks, within normal launch variability.

## Correctness

Both versions agreed in calibration on the SHA-256 of all map chunks at each duration. The timer rejects a nonzero exit, missing output, unrecognized layout, unexpected clock or mismatched map hash. The long simulation changes the height map, so the timer checks the entire map against the duration-specific reference instead of requiring the initial terrain hash. World identifiers change between independent runs. Matching map hashes do not imply identical full saves.

| Simulation ticks | Saved tick counter | Map SHA-256 |
|---|---:|---|
| 8,000 | 9,280 | `e3d48c09fc20f0a19f4543246d2977a1871fea6319bea0831ff450045bb147fe` |
| 480,000 | 481,280 | `2a81d2bf50455fb8790ba251d25187400a723258ebe1c71829cab453375669de` |

## Reproduce

Unset `ARMARC_WINE` and run [compat-setup.sh](../scripts/compat-setup.sh) on a Mac with Rosetta and the Blood toolchain. Then run from the repository root.

```sh
./validation/winegame/perf/run.sh
```

The script prepares a new private directory under `build/`. Allow about 550 MiB plus compiler caches. For a repeat without downloading the archives, set `ARMARC_GAME_ARCHIVES` to the absolute path of a previous trial with `mac.zip`, `game.zip` and `gfx.zip` on the same APFS volume. The script still checks all archive hashes. Each run retains the game saves and logs, raw nanosecond timings in `main.tsv` and `helper.tsv`, and aggregated results in `summary.tsv`. No Steam account or existing player data is needed.

To check the stored measurements without any game downloads, build the Blood driver and compare its output with the saved summary.

```sh
mkdir -p build
out=$(mktemp -d "$PWD/build/check-openttd-XXXXXXXX")
validation/winegame/perf/compile.sh "$out"
"$out/benchmark" "$PWD/validation/winegame/perf/results" --summary > "$out/summary.tsv"
diff -u validation/winegame/perf/results/summary.tsv "$out/summary.tsv"
```

This rechecks the reference hashes recorded in the TSVs and the timing arithmetic. A full local run also verifies all 36 saves against the expected clock and map data. The original measurement used a prefix warmed during calibration. The reproduction script uses round zero to initialize its new prefix. Both exclude initialization from the scored rounds.

### Binary identification

| File used for the measurement | SHA-256 |
|---|---|
| OpenTTD universal executable | `ef3a19e3c1db0a8470d1a60d7368f606b15adc5060c26166c7d264a43dbc69e5` |
| OpenTTD Windows executable | `90c82ddd0136088cd705c95cbe3e249dd9455a5a2fc142693286e23b118e0af7` |
| ArmArc compatibility helper | `9f0d50ba98e01d157045a8ce9bf232755b3d60cf87e409024e760121b847804c` |
| Wine loader | `30b22949b5a438805e3dc80c196fabdfb6cf3e107671de71cc2924292d67b107` |
| Configuration | `634e92b27e265db33cb0f51489621716ba856b2e5da06049be84bcaa5c83e889` |
