# ArmArc v0.2 verification

On December 28, 2026, a fresh archive of the 0.2 source downloaded and verified Blood 0.0.25. See the [Mac configuration and UTC timestamp](host.txt). Run `./scripts/local-check.sh` and then `./scripts/native-bench.sh` to reproduce.

## Execution

The local check passed 87 Blood tests in eight packages. All 39 executable cases matched the expected behavior, including inspection-only rejection and runtime faults. The packaged AppKit report passed its offscreen check. The Windows runner checked six successful [console programs](../../../../winfixtures/README.md) against the same stdout and exit status manifest. No commercial games were tested.

The cache test exercised concurrent writers, damage and recovery, and a one-byte update at the same path. Median lookup plus execution for a 1 KiB example took 232 ms on a cold cache, 33 ms on a hit and 231 ms on the changed input. [Raw launch trials](launch.tsv) use seconds. The [earlier run](../../../cache-results.md) includes the method and shows run-to-run variation.

## Native timing

Each [workload](../../../../nativebench/README.md) passed two additional benchmark checks. The times below are medians per call, excluding compilation and launch.

| Workload | Per instruction | Per block | Ratio |
| --- | ---: | ---: | ---: |
| [Integer sum](sum.txt) | 186.506 µs | 46.692 µs | 3.99× |
| [Sum with a call](call_sum.txt) | 280.938 µs | 183.806 µs | 1.53× |

The change groups instruction budget checks in pure integer code. Both versions use Blood. Guest memory and I/O still use one check per instruction. The ratios do not measure the effect of switching languages or predict game frame rates.

## Metal

The compiled scene produced a 245-byte trace identical to the interpreter output and the original file. Each render matched all 8,192 bytes of the CPU reference. [Metal reports](metal.txt) list the copy probe, scene, alternating rectangles, fixed overlap and MetalFX capabilities in that order. Metal API validation was enabled. Across eight scene submissions, host encoding took 466,126 ns, submission took 62,251 ns, waiting took 3,177,916 ns and GPU rendering took 211,664 ns. These intervals can overlap. The renderer ran offscreen with fixed shaders. MetalFX reports capabilities only.
