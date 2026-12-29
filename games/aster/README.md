# Aster

Aster is an original Windows x64 arcade shooter that exercises ArmArc's x64 and Direct3D 9 paths. Run `aster.exe` on Windows, or select it in ArmArc. The game uses no network, external art, audio, settings, saves or C runtime.

## Play

Press Space to launch. Use the arrows or WASD to steer. Hold Space to fire. Press P to pause or resume and Esc to quit. After losing the ship, release Space and press it again to restart.

Break incoming rocks to earn points. Successive hits on larger rocks expose their bright cores. Rapid kills raise the score multiplier to five. Collect mint-colored crystals for triple shots. The ship starts with three shields and flashes briefly after an impact. A new wave arrives every 900 simulation steps. Best score lasts until the app exits.

## Test modes

Every test uses the same integer simulation and triangle builder as the interactive game. Run one flag per process. Compare redirected stdout as raw bytes, including the final LF. The GUI executable needs a stdout pipe or an explicitly inherited stdout handle in modes that print a digest.

| Flag | Execution | Expected stdout |
| --- | --- | --- |
| `--title` | One title frame without opening a window | [title.txt](title.txt) |
| `--quick` | One title frame with a Direct3D device | [title.txt](title.txt) |
| `--logic` | 120 scripted frames without opening a window | [verify.txt](verify.txt) |
| `--verify` | 120 scripted frames with a Direct3D device | [verify.txt](verify.txt) |
| `--demo` | 180 paced, visible frames with a scripted pilot | Empty |

A successful run exits with status 0. Status 10 or 11 indicates window setup failed. Status 12 through 15 indicates device setup failed. Status 16 through 19 indicates a clear, scene, draw or presentation failure. Status 20 indicates an incomplete stdout write, 21 an interrupted scripted run, and 22 a geometry bound violation.

The digest covers selected gameplay state and every submitted vertex. The scripted run ends at simulation tick 119 with three shields and 925 points. The first frame launches the ship. A digest match checks input to the renderer. It cannot establish pixel accuracy or frame rate. Use ArmArc's Metal readback tests for rasterization.

## Rebuild

Run `./games/aster/rebuild.sh --check` from the project root for a byte comparison. Omit `--check` to replace the executable with a local build. The script uses Clang and a COFF linker. Set `CLANG` and `LLD_LINK` to override their locations. When no standalone lld-link is present it checks the LLVM tool packaged with an installed Rust toolchain. The checked-in executable used Apple Clang 17.0.0 and LLD 22.1.2. Other toolchains can emit different code.

The guest is freestanding C compiled for the Windows x64 ABI. The local import definitions are sufficient to link it without a Windows SDK. It creates a 768 × 432 window, obtains a Direct3D 9 HAL device, sets fixed-function render states, clears the target and sends one untextured triangle list per frame through [DrawPrimitiveUP](https://learn.microsoft.com/en-us/windows/win32/api/d3d9/nf-d3d9-idirect3ddevice9-drawprimitiveup). Each 20-byte vertex carries pretransformed screen coordinates, a depth of 0.5, a reciprocal homogeneous W of 1 and an opaque diffuse color. The artwork, controls and simulation live entirely in the guest. The host receives standard Windows calls.

## Replay keyboard input

Use [input.tsv](input.tsv) with the interactive executable and no flags. At the start of each listed frame, replace the held keys with the comma-separated decimal Windows virtual-key codes in the second column. A dash releases all keys. Hold that state until the next change. Frame 0 advances the animated title by one step. Space launches the ship at frame 1. Escape at frame 292 exits before another draw.

[input-frames.tsv](input-frames.tsv) records 14 vertex tags. A collision costs one shield at frame 55. Frames 76 and 81 show the same pause screen across a key release. Frame 82 resumes play. The first crystal grants triple fire at 182. At 210 the ship has a fivefold multiplier and 875 points.

Each tag starts at 2166136261 for that frame. For every vertex submitted to Direct3D, take X, Y, Z, RHW and diffuse color as little-endian 32-bit words in that order. XOR the tag with each word, multiply by 16777619 and keep the low 32 bits. This excludes the clear color, vertex count and simulation variables. These tags check the interactive draw calls before rasterization.

[tests/input.c](tests/input.c) builds the original simulation and triangle code on the host. It maps the recorded keys to controls in place of polling Windows. To reproduce the expected tags from the project root, run the following commands with a C17 compiler.

```sh
mkdir -p build
clang -std=c17 -O2 games/aster/tests/input.c -o build/aster-input
build/aster-input < games/aster/input.tsv > build/aster-input.tsv
cmp games/aster/input-frames.tsv build/aster-input.tsv
```
