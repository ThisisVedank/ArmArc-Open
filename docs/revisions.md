# Comparing ArmArc's native CPU engines

Run the same three Windows x64 programs through the first native translator, the version with regional instruction budgets and a snapshot of the current checkout. All three use the same Blood compiler, host and guest files. The comparison measures changes in ArmArc. It cannot establish a general language speedup, overhead relative to Windows, or interactive frame rate.

## Run offline

Use an Apple Silicon Mac with the repository's Blood 0.0.25 toolchain, cached dependencies, Apple Clang, the macOS SDK and LLVM `lld-link`. The two historical commits must already exist locally. The [runner](../validation/revisions/run.sh) uses local Git objects and frozen Blood builds. It creates no worktrees or commits and downloads nothing.

```sh
./validation/revisions/run.sh --trials 3
./validation/revisions/run.sh --trials 12
```

Three warm rounds serve as a smoke test. For a performance report, run the second command while the machine is idle. The default is 12 rounds and the accepted range is 2 through 100. Multiples of six give every revision every ordering with its peers. The benchmark runs headless, with audio muted and no Wine process.

Each invocation creates a new private `build/revisions-*` directory and prints its absolute path to stderr. It serially builds three release binaries with `BLOOD_CPU=native`.

| Label | Source |
| --- | --- |
| `initial` | Git archive of `a78e330dd17733cd00209e21a37be0e6aeec71ae` |
| `region` | Git archive of `cee871025d6b253ad917c750673036dcf999535c` |
| `current` | Copy of the working `engine/*.blood` files and `engine/package.lock`, including uncommitted source files |

For `current`, the recorded HEAD identifies the checkout at capture time. The source manifest digest identifies the files actually compiled. The runner checks source hashes during capture and after compilation. Development may continue once the snapshot is complete.

## Workloads and correctness

| Program | Guest argument | Required output | Guest instructions |
| --- | --- | --- | ---: |
| [Prism Run](../games/skyline/README.md) | `--verify` | Four 8-digit tags with LF, 36 bytes | 165,483,566 |
| [Aster](../games/aster/README.md) | `--logic` | `ASTER a8c51f2f` with LF, 15 bytes | 38,979,475 |
| [Prism replay](../compatbench/README.md) | `--replay-qpc` | Twelve copies of Prism's four tags and a clock record, 470 bytes | 1,973,238,310 |

The two short programs use the checked-in binaries. The replay builds separately inside the snapshot from the original game and [replay entry point](../compatbench/replay/replay.c). It draws 12 rounds of 120 frames in one process. It never replaces the released guest or another benchmark's files.

The [reference data](../validation/revisions/inputs.blood) fixes each PE file's SHA-256 digest, expected output, guest instruction count and host event count. A changed compiler can generate a different replay executable. The harness refuses to time it against the old counts. The verified build used Apple Clang 17.0.0 (`clang-1700.6.3.2`).

Every launch must return process and guest status zero, match all fixed bytes and counters, and report the expected cache state, no sleeps and no presented frames. The replay's 432 checksum bytes must match exactly. Its final 38 bytes contain a counter frequency and an elapsed tick count. Each interval must be positive and fit within the reported engine run time. Full replay stdout hashes vary because these readings vary. Static graph sizes and assembly byte counts may differ across revisions but must remain constant on repeats of the same engine and guest.

## Measurement

Each engine and guest combination gets a fresh native cache. A `prime` launch must miss, and a `warmup` launch must hit. Both have trial number zero. Only later `warm` launches, all required hits, contribute to the statistics. The runner rotates workload order and balances the three engine positions every three timed rounds. It reverses the rotation for the next three. At the default 12 rounds this gives 126 launches, with 108 measured samples.

The harness replaces ambient game settings. It enables optimization and statistics, disables vertical sync, requests no frame limit and sets a four-billion-instruction budget. Each child gets a 180-second timeout. The runner rechecks all engine and guest hashes before publishing results. Any failed check invalidates the batch.

| Field | Interval |
| --- | --- |
| `run_ns` | Engine guest loop through final drain |
| `dispatch_ns` | Time the engine reports inside guest dispatch calls |
| `total_ns` | Monotonic time from starting the child through exit, including launch and output redirection |
| `setup_ns` | Engine preparation before execution, including translation and native cache access |
| `qpc_ns` | Replay guest counter interval across all updates, drawing and checksum calculation, before output formatting |

The intervals overlap. Do not sum them. To see whether an optimization helped the guest while adding startup cost, compare the separate `run_ns`, `setup_ns` and `total_ns` rows. Report regressions alongside gains.

## Review a run

- `summary.tsv` also appears on stdout. Each row reports the warm sample count and the median, minimum, maximum and nearest-rank p95 for one workload and metric. Durations are nanoseconds. Even-sized medians average the middle two samples, rounding down to a whole nanosecond.
- The three speedup columns divide the earlier median by the later median. For example, `initial_to_current_x` divides the initial median by the current median. Values below 1 mean the later revision took longer.
- `raw.tsv` preserves every successful launch in execution order, including both preparation phases, cache status, counters, stdout digest and raw QPC readings. The `logs/` directory holds each process's stdout and stderr.
- Keep `host.txt`, `snapshots.tsv`, the per-revision source manifests and `binaries.sha256` with the reports. The private `src/` directory preserves the actual engine sources, including unpublished changes. Review those files before sharing them.

Run the harness tests without launching a game with `(cd validation/revisions && ../../.tools/blood test --frozen --release)`.
