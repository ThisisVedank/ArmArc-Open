# Cache integration measurements

Run `./scripts/build.sh` and then `./scripts/cache-test.sh` on an Apple Silicon Mac. The script executes only repository fixtures. It creates a disposable cache, checks linked results and removes that cache on exit.

## Correctness

On December 28, 2026 the test passed all 20 [existing fixtures](../fixtures/cases.tsv) and four [holdouts](../holdouts/README.md). For accepted programs the uncached interpreter returned the expected full 32-bit value or the specified runtime fault. The cold and warm native launches agreed with the low eight bits exposed by macOS process status. The inspection-only byte_order.exe produced no cache entry. The old unsupported.exe fixture now translates and faults on a null read. The [Win64 test](../scripts/windows-test.sh) also checks 15 programs for exact output and status on both cache misses and hits. Two processes targeting a new directory reported one miss and one hit on the same program. After the test damaged the disposable binary, a miss produced a working replacement. The next lookup found that replacement.

## Lookup and launch time

Apple M4 Pro, macOS 26.5.1 build 25F80, Blood 0.0.25, Apple Clang 17.0.0, SDK build 25C56. Other development work was active. Times are wall-clock milliseconds measured with Bash's `time` keyword. Each interval includes the ArmArc CLI, input validation, translation, key calculation, cache lookup, any required build, execution of the returned program and the exit status check. Input copies and interpreter validation are outside the interval.

| Trial | Empty cache | Unchanged input | One byte changed |
| ---: | ---: | ---: | ---: |
| 1 | 228 | 33 | 227 |
| 2 | 316 | 34 | 243 |
| 3 | 256 | 41 | 242 |
| 4 | 251 | 34 | 320 |
| 5 | 235 | 33 | 233 |
| 6 | 239 | 36 | 233 |
| 7 | 332 | 39 | 241 |
| **Median** | **251** | **34** | **241** |

Each trial used a new ArmArc cache root and the same input path. The first two launches calculated GCD of 1071 and 462, returning 21. The third replaced the executable with one that calculates GCD of 1070 and 462, returning 2. The script then verified hits for the updated input and the restored original. It did not flush macOS filesystem or toolchain caches.

The median warm launch saved 217 ms on this 1 KiB input. Reusing the linked artifact avoids running the assembler and linker. No game, GPU workload or frame rate was measured.
