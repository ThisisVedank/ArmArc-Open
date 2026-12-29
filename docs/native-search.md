# Water Sort on the native engine

[Chris Wellons' Water Sort Puzzle](https://github.com/skeeto/scratch/tree/ffe8e8cc0748feaeb40303f5427ea36dbc9d32bb/water-sort) is an independent graphical game with a Win32 frontend. ArmArc's [opt-in test](../external/native/water-sort.sh) builds a Windows x64 executable from unchanged upstream source, then asks the native engine to translate it on Apple Silicon.

The [author's license](https://github.com/skeeto/scratch/blob/ffe8e8cc0748feaeb40303f5427ea36dbc9d32bb/UNLICENSE) dedicates the software to the public domain. The [game source](https://github.com/skeeto/scratch/blob/ffe8e8cc0748feaeb40303f5427ea36dbc9d32bb/water-sort/water-sort.c) also states this explicitly. ArmArc ships the test and import declarations. It downloads game files only when requested.

## Reproduce the test

Use an Apple Silicon Mac with Apple command line tools and LLVM `lld-link`. The script can find a copy bundled with a local Rust toolchain. To use another LLVM installation, set `LLD_LINK` to the absolute linker path.

```sh
./scripts/setup.sh
mkdir -p bin
(cd engine && ../.tools/blood build --release -o ../bin/armarc-engine)
./external/native/water-sort.sh --inspect
./external/native/water-sort.sh --run
```

* `--inspect` builds the Windows program and checks translation without running the guest.
* `--run` builds the same program, captures game frames from the native engine and checks the replay. It uses a fresh private translation cache. It sends no mouse or keyboard events to macOS and captures no desktop windows.
* `--solve` runs the opening checks, then plays the first puzzle through to victory.
* `--matrix` replays six additional compiler configurations and compares the captures and frame tags.
* `--compare` measures the 15-frame opening with ArmArc's optimizer off and on. `--compare-full` measures the complete 350-frame solution. Both print 20 pairs of timings and their medians.
* `--prepare` keeps the verified source, license, seeds and executable in a private directory under `build/native-search/`. It prints the full command for opening the game with `armarc-engine play`. The other modes clean up after themselves.

The [Windows controls](https://github.com/skeeto/scratch/blob/ffe8e8cc0748feaeb40303f5427ea36dbc9d32bb/water-sort/README.md) include left-click to select a bottle and pour, U to undo, R to reset and Q to quit. The arrow keys switch puzzles.

## What the replay checks

The first puzzle starts from seed 1747729226. The [Windows frontend](https://github.com/skeeto/scratch/blob/ffe8e8cc0748feaeb40303f5427ea36dbc9d32bb/water-sort/main_windows.c) asks for an 800 × 800 window. It registers its own window procedure, uses 32 MiB of scratch memory and draws colored rectangles into a memory bitmap. The final BitBlt presents the picture.

The test moves the guest pointer to (57, 87), selects the first bottle, then moves to (627, 712) and pours into the thirteenth bottle. It allows a repaint before each click because the game updates the active bottle while drawing. It then sends U and Q. A second replay starts at the third bottle at (285, 87).

Both pours are legal. An independent macOS build of the author's unchanged puzzle core returned 44 states for the starting board, no solution after the first pour and 43 states after the alternate pour. The game's `update` sets a red warning for an unsolvable board. Its `renderui` fills the window red, then covers a 779 × 779 area starting at (10, 10). That leaves exactly 33,159 red pixels around the board.

The [Blood verifier](../external/native/verify/main.blood) reads the engine's P6 captures directly.

| Observation | Required result |
| --- | --- |
| Opening board | 56 outlined cells with 12 colors and two empty bottles |
| First pour | One brown layer moves. Exactly 11,100 pixels in two cell interiors and 33,159 warning pixels change. |
| Alternate pour | One red layer moves. Exactly 11,100 pixels change and the border stays dark. |
| Undo | Every output byte matches the opening frame. |
| Quit | The game exits with status 0 after Q and before the frame limit. |
| Translation cache | The first capture misses the fresh cache. Later launches reuse the ARM64 code. |

Each launch has a 90-second timer and a guest instruction budget. This replay passed on an M4 Pro running macOS 26.5.1. ArmArc translated 1,823 instructions in 304 blocks. The game exited after 15 frames. This is a headless GDI test. It does not measure interactive latency, sustained frame rate or Direct3D support.

## Solve the first puzzle

```sh
./external/native/water-sort.sh --solve
```

The [full replay](../external/native/verify/solution.blood) uses 43 source and destination pairs from the first seed's solution. It starts a new game and sends 86 ordinary guest clicks. Each click has a pointer move, press and release. The test checks all 640,000 pixels of frame 346 against the expected solved state. Twelve bottles have a single color each, bottles 2 and 10 are empty, and the game draws a green success border. The last launch repeats the solution and sends Q after 350 frames. The guest must exit with status 0 before the 360-frame limit.

## Compare Windows builds

```sh
./external/native/water-sort.sh --matrix
```

The first five builds keep Clang's default jump table and vectorization settings. The sixth uses `-Os -ffreestanding -fno-builtin -fno-jump-tables` to exercise additional SIMD instructions. The same Blood verifier checked each build. All six produced four byte-identical captures and matching tags for the 15 frames leading up to quit.

| Windows compiler settings | Translated instructions | Blocks |
| --- | ---: | ---: |
| `-O1` | 1,802 | 288 |
| `-O2` | 1,998 | 311 |
| `-O3` | 2,248 | 363 |
| `-Os` | 1,729 | 280 |
| `-Oz` | 1,512 | 282 |
| Freestanding `-Os` | 2,254 | 359 |

## Compare the ArmArc optimizer

```sh
./external/native/water-sort.sh --compare
./external/native/water-sort.sh --compare-full
```

The script snapshots one engine executable and uses one Windows executable. It warms a separate cache for each `ARMARC_OPT` setting. Before timing, it compares the opening captures and all 15 frame tags across settings. The full test also compares the victory capture and all 350 frame tags of the completed puzzle. Timed launches alternate which setting runs first. They disable tracing, use `ARMARC_TEST_MILLIS=0` and advance guest time on virtual waits.

The [Blood comparison](../external/native/verify/compare.blood) checks the work counts and reports the median `run_ns` for each setting. This covers the guest loop and host calls. It excludes process startup, cache lookup and setup. The speedup is the ratio of those medians. There is no minimum speedup required to pass.

The two replays produced different gains on the M4 Pro. Both used engine SHA-256 `6f12edb1332633644bfb641a3fb2a9e7988ead2d82a25404624c96239c28fe48`.

| Replay | Median off | Median on | Speedup | Optimized wins | Guest instructions | Host events |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Opening | 95.80 ms | 58.53 ms | 1.64× | 20/20 | 54,666,361 | 5,587 |
| Full solution | 629.39 ms | 534.65 ms | 1.18× | 18/20 | 154,275,493 | 130,160 |

A second 20-pair batch measured 1.65× for the opening and 1.20× for the full solution. Each row compares two settings of ArmArc. No Windows, Wine or other programming language baseline was measured.

## Provenance and build

The script pins commit `ffe8e8cc0748feaeb40303f5427ea36dbc9d32bb`. It verifies the SHA-256 of `main_windows.c`, `water-sort.c`, `seeds.txt` and `UNLICENSE` before compiling. It invokes Clang directly and checks the resulting imports against four declaration files. The default build uses `-O1 -fno-jump-tables` to keep the original regression test stable. The Windows frontend and puzzle logic are unchanged.

Apple clang 17.0.0 and LLD 22.1.2 produced a 50,688-byte PE32+ executable with 34 imports from Kernel32, User32, GDI32 and MSVCRT. Two independent builds on this machine produced the same SHA-256. Other toolchain versions may produce different binaries.

```text
e8bd4677eb05a5a6b748105ca07895f7c02496d8a353b423ea5b376cefdf0985
```
