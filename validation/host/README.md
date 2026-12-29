# Same-Mac guest comparison

Run from the checkout root on Apple silicon. Use the second command only on a Mac with Rosetta already available.

```sh
./validation/host/run.sh
./validation/host/run.sh --rosetta --trials 12
```

The runner needs an existing `bin/armarc-engine`, Blood 0.0.25 at `.tools/blood`, Apple Clang, and the LLVM linker used by the guest rebuild scripts. Set `LLD_LINK` if those scripts cannot find it. Each script runs with `--check` inside an isolated copy. A different toolchain may fail to reproduce the exact PE. The benchmark stops in that case. It installs nothing.

| Windows input | Work done per fresh process | Required stdout |
| --- | --- | --- |
| [Prism Run](../../games/skyline) `--verify` | 120 scripted updates and 400 × 225 software draws, including four full-frame checksums | [Four tags with LF](../../games/skyline/verify.txt) |
| [Aster](../../games/aster) `--logic` | 120 scripted updates, triangle construction and a cumulative state and vertex checksum | [One tag with LF](../../games/aster/verify.txt) |

Neither workload opens a window, waits for frame pacing or uses a GPU. Aster produces vertices without rasterizing them. Prism checks four frames, so matching tags do not establish that all 120 images agree.

## Builds

Every run creates a private `.runs/compare.*` directory. It contains snapshots of the engine, sources, original PEs, reference bytes, launchers and a new ArmArc cache. Both PEs must match the pinned SHA-256 values and byte-for-byte rebuilds. The [Blood runner](runner/process.blood) checks the Mach-O CPU types and hashes its inputs again before publishing results. It never launches a user-supplied game.

* `arm64` uses a native Mach-O build of the guest C source.
* `x86_64` uses a thin Intel Mach-O build on Rosetta. This option measures the Intel Mac program, without Windows binary loading or Win32 translation.
* `armarc` runs the original x64 Windows PE with `ARMARC_STATS=1` and `ARMARC_OPT=1`.

The native and Intel builds [include the original guest](guest/replay.c) and call its real `start()` once. Local stubs supply the command line, send writes to stdout, and return control on `ExitProcess`. Requests to create a window or sleep fail the run. Apple Clang can eliminate unreachable graphics calls and inline the local stubs. Windows uses imported functions.

The [build script](run.sh) retains each game's C standard, `-O2`, freestanding mode and the Windows settings that disable builtins, stack protection, jump tables, vectorization and loop unrolling. Prism also disables asynchronous unwind tables and stack argument probes. The Intel target disables SSE and SSE2, plus MMX for Prism. Those ISA switches do not apply to Arm. Mach-O builds target macOS 15 and use Darwin's ABI, object format and linker. Each links a [Blood release launcher](guest/main.blood) for its architecture. The PE uses the Windows x64 ABI and LLD. Even the two x64 builds can differ in register allocation and instruction selection.

## Reading the results

The runner prints a summary and the path to the private directory. Keep `summary.tsv`, `samples.tsv`, `host.txt` and `inputs.sha256` together. Use a fresh run directory for each experiment. The [tests](runner/tests.blood) run with `cd validation/host/runner && ../../../.tools/blood test`.

Each round runs each workload once per route in a new process. Route order cycles through all permutations. The two games exchange places every two rounds. The first round requires an ArmArc cache miss. All later rounds require hits. This controls the local ArmArc cache only. Filesystem and Rosetta caches stay as they are. The first round and one warmup appear in the raw samples and stay out of repeat statistics.

| Field | Meaning |
| --- | --- |
| `wall_ns` | Monotonic time around one child launch, stdout and stderr capture, process exit and reap. Includes launcher startup, and ArmArc setup where applicable. |
| `run_ns` | Mach-O measures immediately around guest entry and exit, including the C stubs and the exit jump. ArmArc reports its own guest loop time after setup, including API dispatch and writes. Both include checksum work. |
| `setup_ns`, `dispatch_ns`, `instructions` | ArmArc counters only. Dispatch is part of run time. Setup and run time are both part of wall time. |
| `wall_vs_arm64`, `run_vs_arm64` | Route median divided by the native Arm median for the same workload and interval. A value of 2 means twice the elapsed time. |

The default is 12 repeat rounds. Use `--trials 1..100` to change it. Multiples of 12 balance route and workload order. Medians use the midpoint of the central values rounded down to nanoseconds. The p95 uses nearest rank, so with 12 samples it is the maximum. The runner rejects bad exit codes, wrong output bytes, timeouts and inconsistent counters.

Both intervals measure elapsed time and include scheduling delays. The launchers, executable formats and API implementations differ. These measurements cannot isolate the cost of a language, predict a commercial game's frame rate, or quantify a graphics translation penalty. Record machine load and power state when comparing separate sessions.
