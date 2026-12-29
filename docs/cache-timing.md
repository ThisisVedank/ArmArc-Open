# Warm compiler checks on Apple Silicon

On 29 December 2026 the updated compiler saved a median 3.32 to 3.80 ms across three workloads on one M4 Pro. It finished sooner in 237 of 240 paired invocations. The measurements cover the complete `armarc-engine compile` process on a cache hit. They exclude loading the generated library, opening a game window and gameplay. No FPS or input latency result follows from this experiment.

## What changed

[Cache preparation](../engine/native_cache_dir.blood) still checks each directory component, including permissions and symlinks. Previously it ran a separate ownership query and waited for that process to finish before checking Clang, the SDK and the host. The [updated probe](../engine/native_cache.blood) starts the longer Clang and SDK queries first and runs the ownership query in the same batch. All four must succeed. The numeric owners must pass validation before any directory creation, lock or cache lookup. A concurrent directory creation still requires an additional owner check.

The compiler continues to read and translate the input, generate ARM64 source, fingerprint the toolchain and check the exact assembly, Mach-O file and completion record. The cache key format is unchanged. Exported games already skip the build tool probes and continue to validate their signed resources independently.

## Results

Each row includes 80 pairs. All timings are milliseconds. Wall time includes spawning and waiting for the process. Savings are medians of the differences within pairs, which can differ from subtracting the two wall medians. The percentage is the median of each pair's saving divided by its original time.

| Input | Original median | Updated median | Paired saving | Reduction | Updated faster | Original p95 | Updated p95 |
|---|---:|---:|---:|---:|---:|---:|---:|
| Hello | 25.47 | 22.11 | 3.32 | 12.8% | 80/80 | 29.06 | 25.37 |
| Aster | 31.17 | 28.15 | 3.35 | 10.7% | 80/80 | 34.39 | 30.53 |
| Prism Run | 31.95 | 28.03 | 3.80 | 11.7% | 77/80 | 34.76 | 31.12 |

| Input | Original cache median | Updated cache median | Paired wall saving, first batch | Paired wall saving, reversed batch |
|---|---:|---:|---:|---:|
| Hello | 18.63 | 15.36 | 3.25 | 3.49 |
| Aster | 19.96 | 16.83 | 3.33 | 3.38 |
| Prism Run | 20.67 | 16.89 | 3.60 | 4.00 |

The first batch had three slower updated Prism Run calls. Its p95 rose from 33.32 to 41.28 ms. In the reversed batch p95 fell from 35.07 to 30.58 ms. Both batches are included without trimming. Each p95 uses the nearest rank. System load was uncontrolled and the timing results do not establish a consistent improvement in the slowest calls.

## Reproduction

Use the same engine source snapshot for both builds, changing only the native cache files. Keep a separate copy of the original engine binary. This run used Blood 0.0.25 release builds on macOS 26.5.1 (25F80), Apple Clang 17.0.0 (clang-1700.6.3.2) and SDK build 25C56.

1. Build each variant in its own engine package snapshot with `blood build --release -o /absolute/path/to/variant`.
2. Make a private empty cache directory for each batch. Copy [Hello](../winfixtures/hello.exe), [Aster](../games/aster/aster.exe) and [Prism Run](../games/skyline/prism.exe) beside the two binaries. Use the same absolute input and cache paths for both variants within a batch.
3. Run each command from that directory with an environment containing only `PATH=/usr/bin:/bin:/usr/sbin:/sbin`, `LC_ALL=C`, `ARMARC_STATS=1` and `ARMARC_NATIVE_CACHE` set to the private directory. Pass `compile` and the absolute EXE path as separate arguments.
4. For each input, require an initial miss from the original binary. Discard two alternating warm pairs. Time 40 more pairs, alternating which variant goes first. The Blood runner measured monotonic nanoseconds immediately around each `std.sys.Process.run_status` and captured `cache_ns` separately from stderr. Require a zero exit code, a hit in both stdout and stderr, the same generated module path as the cold build and the same assembly byte and static instruction counts on every warm call.
5. Repeat in reverse input order with the updated binary writing the initial cache and leading the first pair. This verifies that both versions reuse each other's artifacts. Pool the 40 pairs from each batch by input for the wall medians and p95.

## Validation

All nine native cache tests and all three export tests passed with the native test engine. Blood check, lint and release builds passed. The [cache tests](../engine/native_cache_tests.blood) cover owner row counts and identity, cache key agreement with the independent export path, malformed files, concurrent writers, symlinks and recovery. A separate warm Prism check returned exit code 9 for an incorrect `ARMARC_EXPECTED_SHA256` and a hit for the correct digest.

The two raw timing tables are [original first](results/m4-pro/cache/warm.tsv) and [optimized first](results/m4-pro/cache/reverse.tsv). The two local test builds used the same development checkout on this machine apart from the cache changes. Other engine changes in that checkout are independent of this experiment.
