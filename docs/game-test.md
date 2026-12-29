# Game CLI regression tests

Run the [test script](../scripts/game-test.sh) on an Apple silicon Mac with Metal, the Xcode command line tools and a built `bin/armarc-engine`. The script uses the system Bash and tools already on macOS. A lab build can be selected with `ARMARC_ENGINE`. Relative engine paths start in the caller's working directory.

```sh
./scripts/game-test.sh
ARMARC_ENGINE=/path/to/lab/armarc-engine ./scripts/game-test.sh
```

The script copies the engine and fixed repository inputs to a new private `build/game-test.XXXXXXXX` directory. It prints the path before running any cases. The working directory, home, temp folder and native cache belong to that run. Child processes have a clean environment and empty standard input. The script uses headless execution, recorded key states and offscreen rendering. It never opens a game window or sends system keyboard events.

## Coverage

| Check | Expected outcome |
| --- | --- |
| Native compilation | Both games and the D3D9 probe miss on the first compile and hit the same private module on the second. Each optimization mode gets its own module. Running the games must report a hit and guest status zero. |
| [Prism Run](../games/skyline) | Exact title and four verification tags. SHA-256 of all 360,000 top-down BGRX title bytes agrees with the native guest reference. |
| [Aster](../games/aster) | Title and 120-step checksums match. `--quick` and `--verify` present one and 120 frames respectively. `--title` and `--logic` present none. |
| [Direct3D 9 readback](d3d9.md) | All 24 pixel words and separators match the [216 bytes recorded on Windows](../games/d3d9-oracle/windows.txt). |
| Keyboard replay | The compiled default, interpreter and `ARMARC_OPT=0` runs agree on all 270 Prism and 292 Aster tags. The script compares 13 Prism and 14 Aster checkpoints with the independent guest references. A two-frame cap stops after the second presentation. Escape on frame zero exits without a presentation. |
| Capture | Frame 1 is the title at trace index 0. Frame 2 is the first playable frame at index 1. Prism's complete RGB files match native guest references. Aster's second frame has a 768 × 432 RGB payload and the expected panel and shield colors. Existing destinations remain intact. Invalid or unreachable frame requests leave no output file. |
| Errors and instruction limits | Malformed executables and replay rows fail. The tests check exact diagnostics, exit codes, fault addresses and any stdout already written. The [Win64 fixtures](../winfixtures) check budgets immediately before and at writes and process exit, including a write at instruction one million. |

Prism replay tags cover the software framebuffer. Aster replay tags cover the submitted vertex stream. Matching Aster tags alone do not verify the final image. The two interior color samples and separate Windows readback exercise GPU output without requiring identical triangle edge coverage on every device.

## Inspecting a failure

The script stops on the first mismatch and keeps all outputs. Open `cases.tsv` for expected and actual process status. Find each invocation's stdout and stderr under `cases/` using the case name. For example, `cases/run-prism-replay.err` contains every zero-based tag, and its `.selected` file contains the independent checkpoints. Inspect `prism-title.ppm`, `prism-race.ppm` and `aster-play.ppm` for the captured images. A completed run rechecks `inputs.sha256` and saves the result in `inputs.checked`.

The Prism PPM references come from native renders of replay frames 0 and 1, with each BGRX pixel serialized as RGB after the exact binary PPM header. The header has three lines, `P6`, `400 225` and `255`, each followed by LF. Keep these checks independent of the engine under test when updating the fixtures.
