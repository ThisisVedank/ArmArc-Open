# Aster presentation benchmark

This compares two Metal presentation modes in one ArmArc engine build. It uses the same unpaced Windows x64 Direct3D 9 executable for both. The baseline acquires the next drawable on the game thread. The experimental mode requests one drawable ahead of time. Both limit the number of outstanding presentation commands to three.

Run on Apple Silicon with a logged-in desktop, the local Blood 0.0.25 toolchain, Clang and LLD. Supply a trusted engine built with presentation telemetry. The commands run from the repository root.

```sh
# Two 120-frame state checks, then 300 paced calls per mode. No performance comparison.
./validation/presentation/run.sh ./bin/armarc-engine --smoke

# Two state checks, a full warmup per mode, then 12 measured pairs.
./validation/presentation/run.sh ./bin/armarc-engine

# Recompute matched pairs offline from an existing timed run.
./validation/presentation/run.sh --stratify docs/results/m4-pro/integration/raw.tsv
```

For a shorter diagnostic run, add `--pairs 2`. The driver accepts even counts from 2 to 24. Keep the window visible and the screen awake. Leave the display, scale and power settings unchanged. Avoid other graphics tests during collection. Each invocation opens successive game windows and uses a fresh `build/presentation-XXXXXXXX` directory. The script prints its location. It records the temporary Blood store path in `store.txt`.

## What runs

The [build script](../validation/presentation/run.sh) copies the engine and rebuilds the existing [Windows QPC fixture](../validation/presentation/guest/aster.c) twice, checking for identical output. The fixture shares the game's simulation, input and drawing headers. Its instrumented entry point came from the earlier unpaced Aster experiment. The original game files stay untouched. The earlier fixture's SHA-256 was `f221f7e78b334a7c70929f12dfdfe87c03e033d4223b74813c9ccb41d363605d`. Different compiler versions may produce different bytes.

The [Blood driver](../validation/presentation/main.blood) records engine and game digests before the run and checks them afterward. It uses a private native cache, `play`, host display synchronization off and spatial upscaling off. Only `ARMARC_PRESENT_QUEUE` changes between modes. Zero selects the baseline and one selects prefetch. The fixture requests immediate presentation. The timed replay omits its 16 ms sleep.

The driver requires the known 120-frame game and vertex digest on both modes. Each full replay completes 4,100 calls and reports the clock frequency and 4,100 completion timestamps. Two clock queries follow each call, and the fixture retains the second reading. The warmup and every measured replay require a cache hit. A fixed shuffle assigns each mode first in half the pairs. An incomplete process, a timeout, a changed drawable size, invalid clock data, unexpected queue behavior or a mismatch among calls, submissions and completions stops the batch. The logs survive failures.

## Interpreting results

* `host.txt` and `binaries.sha256` identify the machine, tools and inputs. `logs/` retains raw guest output, process status and engine diagnostics.
* `raw.tsv` records each round in launch order. Round zero is the warmup. `visible_calls` counts calls where AppKit reported the window visible. Hidden or partly occluded windows can pass. Inspect that column and the first and last visibility flags in stderr before attributing a result to visible gameplay. A hidden run only measures guest progress under that condition.
* `summary.tsv` excludes warmups. Both modes have a median per metric. The ratio is the median of queued divided by standard within each pair, in millionths. A value of 1,000,000 means equal performance. The interval uses the 2.5th and 97.5th percentiles of 20,000 deterministic resamples of complete pairs. A zero denominator yields `NA`. Treat short runs as diagnostics.
* `guest_millihz` divided by 1,000 gives completed guest calls per second over 4,099 intervals. Higher is better. The 1% low uses the reciprocal of the mean of the slowest 1% of intervals. Lower is better for p50, p95 and p99 intervals. `run_ns` measures the host run. `wall_ns` includes startup and shutdown.
* `drawable_wait_ns` measures game-thread time acquiring a drawable. `present_wait_ns` measures command retirement waits. `present_submit_ns` measures submission. `present_discard_ns` includes draining the final unused request. `present_gpu_ns` covers only commands that returned GPU timing data, so compare sample counts as well. These counters can overlap. Do not sum them into a total.

The optional `--stratify` analysis reads a completed `raw.tsv` without launching a game. It checks the schedule and dimensions, discards warmups and separates complete pairs. Both runs must have zero visible calls for the hidden group, or at least 99% each for the visible group. The latter allows the window to open. All other pairs count as mixed. Groups with fewer than two pairs have no estimate. Use this only with verified data. A table alone cannot establish that a guest completed its replay.

These checks establish guest progress and command completion. The state digest covers the submitted geometry. Displayed frame rate, final pixels and input-to-display latency require separate measurements.
