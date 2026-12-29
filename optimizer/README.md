# Interpreter dispatch experiment

Run `./Benchmark.command` in the repository root. The optimizer package compares three experimental interpreters on identical synthetic register programs. The application interpreter in `runtime/` already resolves branch destinations to instruction indices before execution. This experiment is separate from the ARM64 code generator.

* Map dispatch looks up each instruction by its guest byte offset in a hash table.
* Indexed dispatch resolves offsets to array indices during preparation.
* Linked blocks group straight-line operations. When a step budget expires inside a block, the interpreter finishes only the permitted steps.

The tests check register checksums, return values, step counts and timeout behavior. The warm benchmarks exclude preparation. Cold ones include preparation.

## M4 Pro results

[Raw measurements](../docs/results/m4-pro/optimizer.txt) on macOS 26.5.1, Blood 0.0.25, native CPU target, 15 samples after a 100 ms warmup. Times are medians for the entire workload.

| Program | Map | Indexed | Linked |
| --- | ---: | ---: | ---: |
| Longer blocks, 6,409 guest steps | 107.083 µs | 26.393 µs | 24.752 µs |
| Frequent branches, 7,205 guest steps | 133.816 µs | 25.846 µs | 25.380 µs |
| One cold run, 329 guest steps | 6.972 µs | Unmeasured | 2.538 µs |

In the warm tests most of the improvement came from eliminating hash lookups. Linking blocks improved on indexed dispatch by about 7% and 2% respectively. Preparing the linked representation cost more than building the map. Small test programs fit easily in cache. The results say little about a full game.
