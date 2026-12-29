# Independent Windows game tests

On an Apple M4 Pro running macOS 26.5.1, ArmArc translated two unmodified Windows x64 console games to ARM64. A third game used the optional Wine launcher. Each test checks a game state change. These short runs do not measure 3D performance or establish support for other titles.

| Original Windows release | Execution path | Verified result |
| --- | --- | --- |
| [GuessME 1.0.0](https://github.com/FarzanHajian/GuessME/releases/tag/v1.0.0) | ArmArc ARM64 and Blood interpreter | Low guess, high guess, correct guess, quit |
| [2048-asm 0.7.0](https://github.com/nurked/2048-asm/releases/tag/v0.7.0) | ArmArc ARM64 and Blood interpreter | Two tiles merged, the result moved left and the game quit |
| [Fifteen](https://www.chiark.greenend.org.uk/~sgtatham/puzzles/doc/fifteen.html) | Wine Devel 11.23 | Board solved, move undone, tile region restored |

## Run the two native checks

Use an Apple Silicon Mac with Apple command line tools. The [native test script](../scripts/native-external.sh) downloads both executables from the authors' GitHub releases and verifies their full-file SHA-256 hashes before passing either file to ArmArc. These opt-in tests need an internet connection. ArmArc is not a security sandbox.

```sh
./scripts/setup.sh
mkdir -p bin
(cd engine && ../.tools/blood build --release -o ../bin/armarc-engine)
./scripts/native-external.sh --inspect
./scripts/native-external.sh --run
```

`--inspect` verifies the pinned binaries and prints their metadata and translation status without running guest code. `--run` requires successful translation. It checks the native engine's output against the Blood interpreter byte for byte, checks guest exit statuses and verifies the expected game results independently. It uses a fresh private cache, a one-million-instruction guest budget and a 45-second timer per run. Both modes remove the temporary downloads.

### What the replays verify

* **GuessME** uses `ARMARC_TEST_RDRAND=42` and reads guesses 1, 99 and 42, followed by N. ArmArc supplies Windows line endings. The guest reported a win and quit with status 1 in both engines. The [assembly](https://github.com/FarzanHajian/GuessME/blob/c3756f1943c7b139701702e76bc33ce287a343a8/guessme.asm) calls `ExitProcess` without resetting RCX after writing a newline. The stdout handle in that register is 1 here.
* **2048-asm** receives Up, Left and S. `ARMARC_TEST_MILLIS=200` fixes the clock used to place new tiles. The test strips ANSI color sequences, checks every cell on all three boards and requires a zero exit status. The release starts with two 2s in the third column. The [tagged source](https://github.com/nurked/2048-asm/blob/fafbf6c503281af5b1a0c3b75bcc4a6a9e4f0ecb/test.asm) initializes a different board. The test uses the actual release data.

The replay inputs are test controls. They apply to `run` and `interpret`. None of these commands install a game, call Wine or alter the game executables.

### Keep verified copies for local use

```sh
./scripts/native-external.sh --prepare
```

This option retains both files in a new private directory under `build/third-games/`. Run either of the printed `armarc-engine play` commands from Terminal. ArmArc opens its own Mac console window.

* In 2048, move tiles with the arrow keys. Press S to quit.
* In GuessME, enter one number per line. Answer N to the replay prompt to quit.

When the title shows that the guest has finished, press Return to close the window. The automated checks above use redirected input and compare output bytes. They do not exercise the Mac keyboard or the interactive window.

### Native release provenance

Both release files are unsigned. We checked the tagged source, imports and LLVM disassembly. Each game calls only Kernel32 console, timing and process functions. The instruction mnemonic sequences matched the tagged assembly bodies. This check does not establish a byte-for-byte rebuild. No third-party game code or binary ships in ArmArc.

| Release and license | Bytes | Imported functions | SHA-256 |
| --- | ---: | ---: | --- |
| [GuessME, BSD-3-Clause](https://github.com/FarzanHajian/GuessME/blob/v1.0.0/LICENSE) | 5,632 | 4 | `0e82b4d33c9fea1dd68430293d792b23d5b0e66932cb780684433c672945af4e` |
| [2048-asm, GPL-3.0](https://github.com/nurked/2048-asm/blob/v0.7.0/LICENSE) | 7,724 | 5 | `3ea51c31e228d7959de859dc08bbf17434096a4cd31e95a4641073aa26268c7e` |

## Check Fifteen through Wine

ArmArc could inspect Simon Tatham's Fifteen, but its native engine stopped at an ordinal import from COMCTL32. The Windows program imports 191 functions across 14 libraries. The Wine path handled the extra Win32, GDI and C runtime dependencies.

Use a logged-in Apple Silicon Mac with Rosetta, Apple command line tools and LLVM `lld-link`. The test can find LLD bundled with a local Rust toolchain. Otherwise set `LLD_LINK` to the linker path. The pinned engine uses Wine Devel 11.23. A supplied `ARMARC_WINE` must have a matching `wineserver` beside it.

```sh
./scripts/build.sh
./scripts/compat-setup.sh
./scripts/external-test.sh --run
```

The [test script](../scripts/external-test.sh) downloads one small game. It creates a fresh, temporary prefix under the ignored build directory. Wine needed about 331 MiB for that prefix here. Allow about a minute. A game window will appear briefly. Leave it alone until it closes.

For a visual check, run `./scripts/external-test.sh --frames` instead of `--run`. This option requires existing window capture permission. It fails before launching the game if the permission is unavailable. It selects the launcher's game process by PID and executable path, checks the exact window title, and requests only that window. It never captures the full desktop. The script discards the three temporary images and prefix after the private Wine server exits. A private prefix isolates test files, but Wine can still access host files.

### What the window test checks

The [game ID](https://www.chiark.greenend.org.uk/~sgtatham/puzzles/doc/common.html#common-cmdline) puts the gap immediately left of tile 15. A small [Windows test process](../external/fifteen_probe.c) checks the game's executable path, window owner and live process handle. It reads the game's status bar, sends a left-arrow message, then sends the undo character and requests a clean close. No system-wide keyboard or mouse input is generated.

In `--frames` mode the [Blood helper](../external/capture/main.blood) compares the lower-right tile region after each transition. The move counter and title are outside that region. At least 1% of the region must change on completion. Undo must restore the original image there. The comparison ignores channel differences of 16 or less. Changing window size or switching displays during the test can invalidate the comparison.

On macOS 26.5.1 with Wine 11.23, the game and probe both exited with status 0. The Windows client measured 240 × 266. macOS returned a 102 × 208 window image for this run. Pixel counts vary with window scaling.

```text
Moves: 0
COMPLETED! Moves: 1
Moves: 0
window=102x208 tile_pixels_changed=185 after_undo=0
```

### Fifteen download integrity

The [official collection](https://www.chiark.greenend.org.uk/~sgtatham/puzzles/) publishes the Windows binary under the [MIT license](https://www.chiark.greenend.org.uk/~sgtatham/puzzles/doc/licence.html). The verified 155,720-byte PE32+ GUI program imports 14 DLLs. The standalone download matched the file in the publisher's ZIP. The [PE image digest](https://learn.microsoft.com/en-us/windows/win32/debug/pe-format) matched the nested SHA-256 signature. [OpenSSL](https://docs.openssl.org/master/man1/openssl-smime/) 3.6.4 verified the signed content and Simon Tatham certificate chain against the Mac CA bundle. This was an offline signature check without a revocation lookup.

Each run checks the complete file against this SHA-256 pin before launch.

```text
c051b24d009ffdeb0725ab718e67947a9d1936a8cbbfb52ee7cb9a838315f683
```

The upstream URL can change when a new build ships. A changed digest stops the test. Verify the new publisher build and rerun both modes before updating the pin. No puzzle executable or captured frame is distributed with ArmArc.
