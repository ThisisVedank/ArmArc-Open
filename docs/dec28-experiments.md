# Compatibility and performance experiments on Apple Silicon

This test plan covers the direct ArmArc route, whole-process Wine, and two ways to use DXMT. It records the decision criteria for this run, including the follow-ups prompted by the first measurements. It requires no changes to the installed launcher.

## Windows process ownership

Check both engines before starting an executable. Exercise native success, unsupported imports, both unavailable, loader disappearance and a supported import with unsupported arguments. Compare a null GetModuleHandleW argument with a named module. Check an ordinary program that exits with the same code as a runtime failure. Count actual guest processes. Inspection must never play a game. One confirmed launch may start one game. Test replacement of an inspected file by a same-size executable at the same path. Mark stale decisions and duplicate launches as failures.

Use Fifteen's known move and undo for the Wine route. Check Snake on the native path against the interpreter, including input and restart. Record game state rather than trusting exit status.

## Graphics correctness

1. Use identical [Moonmoth](../validation/d11sprite/README.md) and [Dawn Crossing](../validation/d11/README.md) executables. Compare ArmArc, pinned Wine, pinned Wine with DXMT, and any alternative Wine build both with and without DXMT. Confirm the actual backend from loaded modules and diagnostics.
2. Require all 48 Moonmoth samples plus a full RGBA comparison against the two Windows references. Accept an exact reference match. Report any mixed frame separately and allow only one of the two recorded values at the 352 known coordinates. Check Dawn's readback separately from window motion.
3. In a native ARM64 Blood process, use the native DXMT libraries without Wine. Require a device, texture upload with padding, ordinary drawing, indexed drawing, pixel readback and released resources. Include a deliberately wrong sampler to ensure the comparison detects an incorrect rendering. Distinguish host replay from execution of the Windows binary.
4. Use an independently released Windows game with a Direct3D 11 path. Before launch, fix a reproducible state transition and image checkpoint. Run three fresh launches per route. If a game silently falls back to Direct3D 9, count the game state and record the D3D11 failure separately.

## CPU and frame measurements

Use identical guest bytes across the compared engines. On the same AC-powered Mac alternate the order for 24 warm Prism pairs after one cold pair. Validate all 48 checksums on every 1,440-frame run. Measure the in-game loop and whole process separately. Attribute samples on a diagnostic build only after checking that the emitted machine instructions match.

Use the same Aster replay on each engine. Confirm a matching scene with a held frame and a mismatched control. Collect 12 randomized pairs, six in each order, with one 60-second window sample per run after warmup. Record each game's 4,099 intervals between 4,100 completed Present calls, guest exit, capture overruns and frame hashes. Separate guest progress, captured window changes and physically displayed frames. Capture only the target game. Report exclusions. Repeat the guest test without deliberate frame pacing to estimate the effect of the 16 ms sleep.

Use the median of paired ratios. Resample complete pairs together 20,000 times and report the 2.5th and 97.5th percentiles. Use ArmArc rate divided by Wine rate, or Wine time divided by ArmArc time for fixed work. A lower bound of at least four supports a fourfold improvement for that metric on that setup. An upper bound below four rules it out there. Do not generalize to other games or to implementation language.

Physical input latency requires a high-speed camera with an input-linked light or a switch sensor and photodiode, measuring at least 100 matched events per engine. Without that hardware leave latency open. Compare physical display rates only when the scanout evidence is available. Keep missing hardware, unsupported engines and failed launches outside speed ratios.

## Follow-ups from the initial trials

- The controlled test of The Powder Toy uses the original Windows x64 MinGW release v100.1.400, network disabled, and the SDL direct3d11 preference. Pause 81 particles of dust, release at tick 15 and check that a tracked particle has moved downward more than ten pixels by tick 50. Require two distinct game screenshots. Repeat with Windows 7 compatibility in isolated Wine profiles to test SDL's rotation handling.
- The arm64 Wine path requires a matching backend on a supported system. Inspect the loader and OS before attempting to integrate CPU callbacks.
- Stop short of recommending any backend as the default until an independent game shows a verified compatibility or performance benefit through that backend.
