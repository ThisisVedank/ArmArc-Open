# Benchmark the ARM64 optimizer

Use an Apple Silicon Mac with the repository's Blood toolchain, Apple Clang and macOS SDK installed. Build `bin/armarc-engine` first. Run the following from the repository root while the machine is otherwise idle.

```sh
./perf/run.sh --interpret
```

The wrapper builds only the Blood benchmark runner and uses local files. It downloads nothing. Omit `--interpret` for native comparisons alone. Use `--trials 24` for more warm pairs. The default is 12 and the accepted range is 12 through 200.

The runner prints the summary TSV to stdout and the new private `build/perf-*` directory to stderr. That directory holds the input snapshot, ten isolated native caches and the following reports.

| File | Contents |
| --- | --- |
| `summary.tsv` | One row per workload and mode. Single cold wall time, warm medians and nearest-rank p95s in nanoseconds. Interpreter rows summarize three independent launches. |
| `raw.tsv` | Chronological samples, pair order, cache state, OS and guest exit codes, stdout SHA-256, instruction count, frames, startup, execution and available Metal counters. Blank fields mean unavailable. |
| `host.txt` | UTC start, trial count, CPU, RAM, OS, compiler and SDK. |
| `sha256.txt` | SHA-256 of the engine, two guests and two output references. Use `shasum -a 256 -c sha256.txt` from the result directory to verify the snapshot. |
| `assembly.tsv` | Size and SHA-256 of the emitted assembly for each program and optimizer setting. |

## What runs

The runner launches the headless engine in a fresh process for every sample. Guest sleep is virtual. The visible display, refresh rate and interactive input are outside this measurement.

| Workload | Guest argument | Expected stdout | Presented frames |
| --- | --- | --- | ---: |
| Prism | `--verify` | [Four frame tags](../games/skyline/verify.txt) | 0 |
| Prism | `--demo` | Empty | 240 |
| Aster | `--logic` | [Simulation tag](../games/aster/verify.txt) | 0 |
| Aster | `--verify` | [Simulation tag](../games/aster/verify.txt) | 120 |
| Aster | `--demo` | Empty | 180 |

The runner sets `ARMARC_OPT=0` and `ARMARC_OPT=1` in alternating order, with a dedicated fresh cache per condition and workload. Each condition starts with a cold miss and one warmup hit. Warm pairs follow. The summary excludes both of those initial samples from the warm statistics. Each of the five workloads contributes 28 native launches at the default settings. The optional interpreter controls run after all 140 native launches and add 15 rows.

Every engine process receives `ARMARC_STATS=1`, `ARMARC_VSYNC=0`, `ARMARC_FRAME_LIMIT=0`, `ARMARC_BUDGET=2000000000` and its own cache path. The runner discards other ambient `ARMARC_*` overrides. A child has a 180-second timeout.

`wall_ns` measures process launch through exit and output collection. `run_ns` covers the guest loop and final drain. `dispatch_ns` measures calls into guest execution. Metal spans can overlap the CPU. Adding these times would double count work. With 12 warm samples, the nearest-rank p95 is the maximum. These headless times cannot establish interactive frame rates.

## Rejected runs

The runner checks the snapshot against the originals before measurement, requires distinct emitted assembly per optimizer setting and verifies reported assembly sizes. It rejects missing or duplicate counters, unexpected cache states, nonzero exit codes, wrong stdout bytes and mismatched guest work across conditions. It checks both executable trees, reference files and the host toolchain again before writing the reports. If any check fails, discard that batch. Equal stdout and frame counts do not establish pixel equality for the silent demos.

Run the harness tests with `(cd perf && ../.tools/blood test --engine native --release)`.
