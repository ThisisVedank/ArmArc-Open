# ArmArc integration results

28 December 2026 · Apple M4 Pro · 24 GB · macOS 26.5.1 · Blood 0.0.25

The [integration spec](runtime-integration.md) covers two separate launch routes. In native mode ArmArc runs the Windows executable, handles Win32 calls and owns the window. It can now delegate supported Direct3D 11 draws to an ARM64 build of DXMT. In Wine mode the whole game starts under Wine. Switching routes means starting over.

## What changes for a player

The [library](launch-recovery.md) checks the executable and selected helper after confirmation. Changing either cancels that launch. The native translator verifies the bytes it actually consumes. Wine reopens the path after its helper verifies the file, so a concurrent replacement remains possible.

If the game reaches a recognized unsupported operation, ArmArc offers a fresh Wine session when available. Cancel comes first. The detection uses a launch-specific diagnostic and an exit code. A normal exit with code 124 and an instruction timeout both leave Wine closed. The library remembers the failure for that executable and native engine build. A player can explicitly retry native mode.

The [automated launcher checks](../validation/launch/README.md) use a substitute Wine loader and scripted dialog choices. In a separate process test, a named `GetModuleHandleW` request failed inside the native dispatcher. The same executable printed `NAMED!` and exited with code zero under Wine Devel 11.23 in a private prefix. Wine reported OLE errors during initialization. The live AppKit dialog still needs a manual check.

## Native DXMT

The [adapter](dxmt-native.md) passed the unmodified Moonmoth and Dawn Crossing guests on both the interpreter and ARM64 compiler. Moonmoth matched every pixel of the 384 by 256 Windows WARP reference. The two guests also matched all 78 sampled Windows colors. Dawn completed 180 vertex checks with one native device per session. Its Windows reference covers only 30 points. On three separate frames, the two Mac renderers differed by one channel level on up to 122 of 147,456 pixels.

Dawn also completed 180 frames in a Mac window. Frame 91 matched a full RGB capture of the same simulation step rendered in isolation. The missing-library control stopped without silently switching to another renderer.

Leave `ARMARC_DXMT` unset for normal use. The opt-in adapter accepts ArmArc's current D3D11 subset. It reads the rendered image back to the CPU before display, so a matching image establishes correctness for these guests only. The local build used four verified upstream shader resources because the Xcode Metal compiler was unavailable. The native libraries stay outside Git.

## Does Metal drawable prefetch help?

Keep the current default. Across the 11 pairs where both windows stayed hidden, prefetch increased completed guest calls by 0.020% and lengthened the 99th percentile interval by 1.76%. That interval describes the slow end of the replay. The new path did not reduce it.

| Hidden window, 11 matched pairs | Default median | Prefetch median | Median paired change |
| --- | ---: | ---: | ---: |
| Completed guest Present calls per second | 120.005 | 120.029 | +0.020% |
| 95th percentile interval | 9.132 ms | 9.234 ms | +0.69% |
| 99th percentile interval | 9.312 ms | 9.480 ms | +1.76% |
| 1% low, calls per second | 104.59 | 102.00 | −2.11% |

The last of the 12 scheduled Aster pairs changed visibility. The default window was visible for 1,934 of 4,100 calls and the prefetch window for 4,098. I kept that pair in the original summary. After seeing the change, I separated pairs by visibility and ran four additional pairs with the same [binaries](results/m4-pro/integration/binaries.sha256). The follow-up had three mixed pairs. Only one pair met the 99% visibility threshold on both runs. It recorded 232.7 and 374.6 completed calls per second respectively. One pair cannot establish a repeatable speedup. None of these counters measures actual display refresh.

All 32 timed runs completed all 4,100 submissions each. The peak was three commands in flight. Every prefetch run reused 4,099 drawables. The guest requested immediate presentation with display sync and spatial scaling disabled. The guest rendered 768 by 432 pixels, with a 2304 by 1296 backing surface.

The [protocol](presentation-bench.md) explains the 20,000 paired bootstrap resamples. Each change above is the median of ratios within pairs. A ratio of the two displayed medians can differ. The timed executable was built in the shared development checkout before final DXMT diagnostics and test changes. The hash above identifies that exact build. The isolated branch build received separate smoke checks.

| Aster series | All observations | Full summary | Visibility check |
| --- | --- | --- | --- |
| 12 scheduled pairs | [Rows](results/m4-pro/integration/raw.tsv) | [All pairs](results/m4-pro/integration/summary.tsv) | [11 hidden](results/m4-pro/integration/visibility.txt) |
| 4 follow-up pairs | [Rows](results/m4-pro/integration/follow-up-raw.tsv) | [All pairs](results/m4-pro/integration/follow-up-summary.tsv) | [1 mostly visible](results/m4-pro/integration/follow-up-visibility.txt) |

## Independent Windows game

[LibreQuake](independent-benchmark.md) completed the same 4,528-frame replay three times under WineCX with WineD3D on Vulkan and three times under WineCX with DXMT. Rates varied too much to rank them. Stock Wine Devel logged a framebuffer error on both attempts. ArmArc stopped before gameplay because the executable requires Windows thread-local storage initialization and callbacks. Neither receives a speed score.

The next native compatibility test should use a small Windows guest that needs TLS initialization before its entry point. After that passes, inspect FTEQW again to identify the next missing operation. It imports 393 symbols, so adding TLS alone cannot guarantee that it will run.

## Reproduction

The isolated branch build passed 431 native Blood tests across the engine, compatibility helper, library and two benchmark packages. The total includes the export test run separately with a private engine. The 113 game-engine invocations passed, along with 15 launcher command checks and nine launcher scenarios. Both the app bundle and an exported game passed local signature verification. These are ad hoc development signatures.

Start with `./scripts/desktop.sh` on an Apple Silicon Mac. The [launcher checks](../validation/launch/README.md), [Aster protocol](presentation-bench.md), [DXMT setup](dxmt-native.md) and [LibreQuake guide](independent-benchmark.md) include the tools and input versions for each run. Run one timed workload at a time. Use `ARMARC_DXMT_WINDOW_TEST=1` for the optional windowed check.

The retail CrossOver application, visible frame delivery and physical input latency have no measurements in this series.
