# Export a game as a local Mac app

On an Apple Silicon Mac, build the release engine and export a trusted, self-contained Windows x64 program. The destination must be a new `.app` in an existing writable directory. The input stays unchanged.

```sh
./scripts/engine.sh
./bin/armarc-engine export "games/skyline/prism.exe" "$HOME/Prism Test.app"
open "$HOME/Prism Test.app"
```

The export command prints the app's absolute path. You can move it or launch it from Finder. To replace a previous export, choose a different destination. Existing files, directories and symlinks, including dangling links, are rejected.

## Requirements and limits

- Export uses the local Blood-built engine, Apple Clang, the macOS SDK selected by `xcrun` and Apple's `codesign`. Install the Xcode Command Line Tools before exporting.
- The target is Apple Silicon running macOS 15 or later. The app records the optimizer and alternate floating-point settings used at export. If the target CPU lacks the required alternate floating-point support, export again on that Mac or set `ARMARC_AFP=0` when exporting.
- Only one PE is bundled. This command does not collect adjacent game data, external DLLs, installers, launchers or network services. A successful export shows that ArmArc translated and linked the program. Unsupported runtime behavior can still prevent play.
- The app contains the original executable and translated code. Keep it local unless you have permission to redistribute them. Ad hoc signing checks the local bundle's integrity. It provides no publisher identity, notarization or sandbox. Run only trusted programs.

## What the app contains

| Path beneath the app | Purpose |
| --- | --- |
| `Contents/MacOS/ArmArcGame` | Native ARM64 copy of the running engine, signed as the app launcher |
| `Contents/Resources/program.exe` | Exact, unmodified input bytes |
| `Contents/Frameworks/ArmArc.dylib` | Existing signed ARM64 translation |
| `Contents/Resources/ArmArc.txt` | Versioned ABI, original basename, code generation options and BLAKE3 fingerprints of the PE, library and generated assembly |
| `Contents/Resources/ArmArc.icns` | Optional local app icon |
| `Contents/Info.plist` and `Contents/_CodeSignature` | Bundle metadata and local signature |

[The exporter](../engine/export.blood) checks the native cache entry against the input and generated assembly, builds in a private staging directory and runs strict signature verification. It then claims the requested name exclusively with mode `0700` and moves the complete `Contents` tree into place on the same volume.

[At launch](../engine/export_manifest.blood), the engine identifies the app by its own executable path and verifies the bundle signature and fixed resource layout. It parses the bundled PE, regenerates assembly in memory and compares the data and code against the signed manifest before loading the library. Launch needs no checkout, compiler cache, Clang invocation or original game directory. The guest sees its original basename on the command line. Arguments passed to the launcher go to that guest.

## Verify a build

```sh
(cd engine && ../.tools/blood test --engine native --release -k 'app export')
./scripts/export-test.sh
```

The integration test briefly opens Prism and Aster. Each runs muted for three frames. It uses a private directory, paths containing spaces, a relocated app, `/private/tmp` as the working directory and `ARMARC_NATIVE_CACHE=/invalid`. It verifies embedded code use, guest exit status, unchanged input bytes and the absence of overwrites. It also checks that altered PE and library bytes fail, and that a mismatched manifest still fails after the outer app receives a fresh ad hoc signature. The test waits for each direct child to exit before removing its temporary files.
