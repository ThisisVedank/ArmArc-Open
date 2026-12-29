# Prism Run

Drive three kilometres along a coastal highway. Steer into cyan prisms to refill the boost meter and avoid the striped red barriers. A hit costs one shield and slows the car. The third hit ends the race. Beat your best gem count before closing the game.

[prism.exe](prism.exe) is an original 32 KiB Windows x64 game. It contains the road, skyline, vehicles, controls and lettering. It needs no assets, installer, network connection or C runtime.

| Key | Action |
| --- | --- |
| Space | Start, pause, resume or retry |
| Left and right arrows | Steer |
| Up arrow | Use boost |
| Down arrow | Brake |
| Escape | Quit |

## Run and check

On a Windows x64 machine open the executable to play. The same binary supports unattended runs. For the headless modes, pipe or redirect standard output to capture bytes. The executable uses the Windows GUI subsystem.

| Argument | Behavior |
| --- | --- |
| No argument | Open the window and use keyboard controls |
| `--demo` | Open the window and replay 240 frames with a 16 ms sleep per frame. Escape or closing the window ends it early. |
| `--quick` | Render the title screen in memory and print its eight-digit tag with one LF |
| `--pixels` | Write the title screen as 360,000 bytes of top-down 400 × 225 BGRX pixels. All X bytes are 255. |
| `--verify` | Simulate and draw 120 frames without a window or sleeps. Print tags for frames 0, 1, 59 and 119 in [verify.txt](verify.txt) order. |

Successful runs exit with status 0. The first line of [verify.txt](verify.txt) is the `--quick` reference. The SHA-256 digest of `--pixels` is `807fa1a2bcf46682338a08f3fbee113766aa0652c89075984a50a5beae4fb04a`.

Each tag starts with the unsigned value 2166136261. For each 32-bit pixel in row order, XOR the current value with that pixel, multiply by 16777619 and keep the low 32 bits. The hexadecimal text uses lowercase digits and ends with LF. These tags compare game state and raster output before Windows scales the image. They do not measure window presentation.

The replay starts on the title screen. Frame 1 starts the race, frame 59 includes a collected gem and a right turn, and frame 119 follows a barrier collision. One update always represents 1/60 of a simulation second. Actual display speed depends on rendering, scheduling and the sleep interval.

## Build the guest

From the project root on macOS, run `./games/skyline/rebuild.sh --check` to compare a fresh build with the supplied PE. Omit `--check` to replace the PE. The script uses Apple Clang and LLVM LLD. It can find the linker bundled with a local Rust toolchain. Set `CLANG` and `LLD_LINK` for alternate paths. Different compiler versions can produce different bytes.

The Windows program is freestanding C, an input to ArmArc's Blood runtime. [prism.c](prism.c) contains the simulation and drawing order. [scenery.h](scenery.h) projects a curved road through a 240-pixel focal length using integer centimetres. [paint.h](paint.h) draws the pixel art and lettering. [win32.h](win32.h) owns the Windows message pump, keyboard polling, output and GDI presentation. The only imports come from USER32, GDI32 and KERNEL32. No code inside the guest detects ArmArc.

The guest compiler disables floating-point vectors and jump tables. The resulting workload tests ordinary integer code, indexed loads and stores, register-indirect Windows calls and real framebuffer submission. It supplies no evidence of support for general shader programs, audio, SIMD or larger commercial games.

## Replaying keyboard input

[input.tsv](input.tsv) exercises the interactive game, with no command-line arguments. At the start of each listed frame, replace the down keys with the comma-separated decimal Windows virtual-key codes in the second column. A dash releases all keys. Hold that state until the next row. Frame numbers start at zero. Escape at frame 270 exits before another image is drawn.

[input-frames.tsv](input-frames.tsv) contains expected tags for 13 frames before display scaling. Frame 32 collects the first gem. Frames 41 and 44 show the same pause screen across a key release. Frame 45 resumes. The player hits barriers at 60, 136 and 211, restarts at 224 and brakes on the new run. These tags came from independent ARM64 and x86-64 Mac builds of the original simulation and pixel code. This path tests key handling separately from the built-in demo.
