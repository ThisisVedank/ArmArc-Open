# ArmArc

ArmArc is an experimental Windows x64 game runtime for Apple Silicon written in Blood. The [game library](docs/library.md) launches supported programs through an ahead-of-time ARM64 compiler or a separate Wine installation. The native engine implements a subset of Win32, Direct3D 9 and Direct3D 11. Compatibility depends on the executable and on the operations the game uses.

The [0.5 client](docs/release.md) can find games installed in CrossOver and MacNative, send install and play requests to Windows Steam, and open matching Heroic and OneClick profiles. You install those clients separately.

ArmArc is open source under [GPL-3.0-only](LICENSE). See [third-party notices](NOTICE.md) for the MacNative data and other components.

Only run games you trust. ArmArc has no sandbox. Games can access files on this Mac.

## Try a Windows program

Use an Apple Silicon Mac with macOS 15 or newer and Apple command line tools. Setup downloads the pinned [Blood 0.0.25 toolchain](https://github.com/anomalyco/blood/releases/tag/v0.0.25) into this checkout and verifies the archive digest.

```sh
./scripts/desktop.sh
open build/ArmArc.app
```

Open the [game library](docs/client.md) to browse Steam titles, install through Steam, [import a Windows PC list](docs/steam.md) or link an existing launcher. The [OpenTTD validation](docs/winegame.md) covers a Windows game running through Wine.

Select **Prism Run** or **Aster** and press **Play**. Use **Add EXE** to inspect a Windows executable. The library checks the file again before playing it. If native execution stops on a recognized unsupported operation, [launch recovery](docs/launch-recovery.md) can offer a new Wine session. Unsaved game state cannot transfer.

The game engine is `bin/armarc-engine`. The smaller `bin/armarc` compiler below handles console fixtures. Its scene program exits with zero and writes a graphics trace to stdout.

```sh
./scripts/build.sh
./bin/armarc inspect winfixtures/scene.exe
./bin/armarc run winfixtures/scene.exe
./bin/armarc compile winfixtures/scene.exe build-example
./build-example/program
```

Choose a fresh output directory for each compile. Use `eval` for the full unsigned 32-bit result without guest stdout. Use `run` for stdout and the low eight bits as process status. Guest faults return 124, which can also be a normal return. Use `emit` for assembly and [cache](docs/cache.md) for reuse of previously linked programs.

## Try the renderer

```sh
./scripts/scene.sh
```

The [scene program](winfixtures/scene.s) sends a predefined Direct3D 11-style command stream through WriteFile. The script compares the interpreter and native outputs with the original trace, replays the compiled output through Metal, then checks all 2,048 pixels against a CPU reference. It renders offscreen. The [MetalFX probe](metalfx/README.md) checks which effects the device supports without applying them.

## Verification and performance

The [integration results](docs/integration-results.md) cover launcher recovery, Metal presentation, native DXMT and a Windows LibreQuake replay on an M4 Pro.

| Command | What it checks |
| --- | --- |
| `./validation/launch/check.sh` | [Executable changes, Wine availability and launch recovery](validation/launch/README.md) |
| `./validation/presentation/run.sh ./bin/armarc-engine --smoke` | [D3D9 drawable prefetch](docs/presentation-bench.md). Omit `--smoke` for 12 paired trials |
| `./validation/dxmt/check.sh` | [Native DXMT with real Windows guests](docs/dxmt-native.md). Build the libraries first and set `ARMARC_DXMT` |
| [Independent game benchmark](docs/independent-benchmark.md) | Windows 3D replay and renderer checks for each available engine |
| `./scripts/test.sh` | Blood tests, 20 [original fixtures](fixtures/README.md), 15 [Win64 cases](winfixtures/README.md) and four [holdouts](holdouts/README.md), including cache tests |
| `./scripts/local-check.sh` | The same checks plus AppKit, Metal trace replay, MetalFX and a GPU copy test on a logged-in Mac |
| `./scripts/cache-test.sh` | [Launch time and invalidation](docs/cache-results.md) after building the CLI |
| `./scripts/native-bench.sh` | [Native code timing](nativebench/README.md) with per-instruction and per-block limits |
| `./Benchmark.command` | [Dispatch](optimizer/README.md), [compiler stages](docs/cpu-benchmarks.md), arithmetic and pipeline lookup |

The GitHub Actions workflows run on manual dispatch. Local development uses the [Blood skill](.agents/skills/blood/SKILL.md) from Anomaly's v0.0.25 distribution under its [MIT license](.agents/skills/blood/LICENSE). Runtime, compiler, benchmark, UI and graphics logic use Blood. Build scripts call Apple tools. The desktop package uses an AppleScript bridge to AppKit and the renderer uses original Metal shaders.

See [v0.2 verification](docs/results/m4-pro/v0.2/README.md), [architecture and constraints](docs/design.md), [renderer timing](renderer/README.md), [Metal copy measurements](metal/README.md) and the [GitHub issues](https://github.com/ThisisVedank/ArmArc-Open/issues).
