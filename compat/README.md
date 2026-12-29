# Windows compatibility with Wine

Use this route when ArmArc's native engine cannot run a game. The Blood launcher checks the Windows executable, selects its private profile and passes the original file to Wine. The game stays in its installation directory. No native Mac executable is generated on this route.

**Only run trusted, authorized Windows software.** A separate Wine profile keeps settings and saves apart. It offers no security boundary. Wine can access macOS files through its drive mappings, including `Z:` pointing at `/`. Software can use the network and modify files with your account's permissions. A game may also write next to its executable.

## Inspect a game folder

```sh
./bin/armarc-compat dependencies "/path/to/Game Folder/Game.exe"
```

This read-only command lists direct imports of an x86 or x64 executable. It checks for files beside the EXE using the volume’s filename matching rules and compares local DLL headers with the game architecture. For Unity games, keep the EXE, UnityPlayer.dll and game data together. Wine or Windows can supply many imports without a local copy.

The check runs independently of Wine and never loads the DLLs or creates a prefix. It skips links, system directories, indirect imports and delay-loaded libraries. It accepts up to 128 ordinary import descriptors and plain ASCII names up to 255 bytes. Exit code 0 means inspection succeeded. It does not establish playability.

## Setup on Apple Silicon

Run from the project root. The optional download needs Apple command line tools, an existing Rosetta installation and 2 GiB of free space.

```sh
./scripts/compat-setup.sh
./bin/armarc-compat status
./bin/armarc-compat status games/skyline/prism.exe
./bin/armarc-compat run games/skyline/prism.exe --verify
```

The first command builds the launcher and installs [Gcenx's Wine Devel 11.23 macOS package](https://github.com/Gcenx/macOS_Wine_builds/releases/tag/11.23) under `.tools/compat/11.23` in this checkout. The archive is about 215 MiB and the extracted directory about 870 MiB. [Upstream packaging details](https://github.com/Gcenx/macOS_Wine_builds) describe the build. [Wine's LGPL license](https://github.com/wine-mirror/wine/blob/wine-11.23/LICENSE) applies to Wine itself. Bundled components have their own licenses. ArmArc does not include the third-party binaries in Git or its app bundle.

The installer verifies the pinned archive SHA-256 before extraction. On installation and subsequent runs it checks the SHA-256 and code signatures of both command-line binaries, `wine` and `wineserver`. These have ad-hoc signatures. The app wrapper is unsigned and failed macOS Gatekeeper assessment on the test Mac. The digests establish a match with the pinned release, without establishing a Developer ID. The script makes no changes to Gatekeeper, quarantine metadata or global software. If macOS blocks a build, use a trusted, permitted Wine installation.

### Use an existing Wine installation

Set the absolute path to a trusted command-line loader. Supplying this variable to setup skips the Wine download.

```sh
export ARMARC_WINE="/Applications/Wine Stable.app/Contents/Resources/wine/bin/wine"
./scripts/compat-setup.sh
./bin/armarc-compat status "/path/to/Game Folder/Game.exe"
./bin/armarc-compat run "/path/to/Game Folder/Game.exe" "--argument with spaces"
```

An explicit `ARMARC_WINE` always wins. An invalid value fails the check. Otherwise the launcher looks for the pinned engine relative to its own binary, followed by Wine Stable, Wine Devel and Wine Staging under `/Applications`. The launcher never searches the current directory, the game directory or `PATH` for Wine. A packaged host can supply `ARMARC_WINE` directly.

## What each command does

`status` never launches a process, creates a profile or initializes Wine. With a file it also checks for a regular Windows x86 or x64 GUI or console executable. It recognizes PE headers and rejects DLLs. It cannot predict whether a game, its drivers, a store client or its graphics requirements will work.

| Field | Meaning |
| --- | --- |
| `engine_state`, `engine` | `available` and the selected executable path, or `missing` |
| `game`, `architecture` | Canonical executable path and `x64` or `x86` |
| `prefix_state`, `prefix` | `new`, `ready` or `unsafe`, plus the absolute Wine prefix path |

`run FILE.exe [ARG ...]` is the only command that starts a game. It passes arguments individually, changes the child working directory to the executable's directory and inherits stdout and stderr. It returns the guest process exit code when available. Before launch, usage errors return 2, unsupported input 3, a missing engine 4, an unsafe profile 5 and file or process errors 6. A game may return the same codes. Use `status` first to distinguish setup problems.

### Profiles and save data

The default root is `~/Library/Application Support/ArmArc/Prefixes`. To keep profiles elsewhere, set `ARMARC_PREFIX_ROOT` to an absolute directory under a trusted parent. Choose a fresh directory or one you control without group or world write permission. Do not point this at another application's bottle. The launcher expands the macOS `/tmp/` and `/var/` aliases, rejects linked ancestors, linked profile directories and unrelated profiles, and creates each slot with mode 0700. A marker file records the slot's identity.

The slot name is the BLAKE3 digest of the canonical executable path. Updates at that path reuse the profile. Moving an installation or selecting a different executable gives it a separate profile. This also separates an installer from a game's main executable. Use a self-contained installation with its own files. The launcher supplies a private `HOME` and `WINEPREFIX`, filters inherited environment variables and disables Wine's menu builder. It ignores the caller's `WINEPREFIX`. A fresh profile used about 334 MiB on the test machine. Preserve that directory if it contains game saves.

Wine may log an error for the disabled `winemenubuilder.exe` or setup and RPC messages during profile creation. Check the game exit status, expected output and other diagnostics before concluding it works. No registry edits, extra Windows components, anti-cheat bypasses or graphics overrides are applied.

## Checks

```sh
(cd compat && ../.tools/blood test --release)
./compat/smoke.sh
./compat/smoke.sh --with-x86
```

The optional smoke test requires the pinned loader. Six original x64 fixtures are copied in turn to a disposable filename with spaces and an ampersand. Each must produce the expected byte stream and exit code from [cases.tsv](../winfixtures/cases.tsv). The x86 option additionally builds the original [32-bit fixture](check32.s) with Clang and LLVM `lld-link`, checks x86 detection and requires exit 42. It accepts `CLANG` and `LLD_LINK` overrides. The test waits for its own Wine server to stop and removes only its test profile. Logs remain in `build/compat-check/test-*`.

On an M4 Pro running macOS 26.5.1 with Wine 11.23, [Prism Run](../games/skyline/README.md) returned its reference tags and the expected 360,000-byte image. [Aster](../games/aster/README.md) returned the expected title and replay tags. Both timed visible demos exited successfully without graphics diagnostics. Aster's hidden Direct3D 9 checks emitted OpenGL `GL_INVALID_FRAMEBUFFER_OPERATION` errors even though the simulation and triangle tags matched. Treat those hidden results as checks of the guest output only. The visible demos did not verify final screen pixels.

Use the [Fifteen gameplay check](../docs/external.md) to test a separate published Windows game, or the [paired benchmark](../compatbench/README.md) to time the same headless program through both launchers.
