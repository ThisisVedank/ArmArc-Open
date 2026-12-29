# Timing generated ARM64 code

Run `./scripts/native-bench.sh` from the project root. ArmArc emits two versions of each input. The script renames the entry symbols, assembles the functions and links them to a Blood benchmark in a fresh package under `build/native-*/`. This keeps link inputs isolated. Both functions run natively on the same Mac.

Both inputs sum 1 through 120,000. The reference backend checks the instruction budget before every instruction. The optimized backend charges for a whole basic block on entry. Both must return 2,905,092,704 in W0, the full wrapped 32-bit sum. The benchmark verifies this before timing and checks every timed result. A warm-up precedes 20 pairs of 128 calls. The first variant alternates every pair. Timing includes the call and result check and excludes parsing, compilation, linking and process startup.

## M4 Pro sample

Apple M4 Pro, macOS 26.5.1, Blood 0.0.25. Each value is the median duration per call.

| Workload | Per instruction | Per block | Speedup |
| --- | ---: | ---: | ---: |
| [Four-instruction loop](../docs/results/m4-pro/sum.txt) | 185.958 µs | 46.585 µs | 3.99× |
| [Same sum with a subroutine](../docs/results/m4-pro/call_sum.txt) | 279.415 µs | 179.090 µs | 1.56× |

The first workload spends a large fraction of its time checking the budget. The call and return in the second workload introduce additional block boundaries. The speedup comes from changing how often the generated code checks its limit. Both compilers are written in Blood. These measurements do not establish a language advantage or predict game performance.
