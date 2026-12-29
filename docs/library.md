# ArmArc game library

Open ArmArc and select **Prism Run** or **Aster**. The library checks each selected executable with both engines. Press **Play** to start it. The game opens in a separate window. Only one game runs through the launcher at a time.

| Mode | What Play does |
| --- | --- |
| Native ARM64 | ArmArc translates the supported Windows x64 instructions, builds the translated code with Apple's tools and caches it locally. A successful inspection confirms that translation is possible. The game can still request an unsupported Windows service while running. |
| Wine | ArmArc uses an optional Wine installation and a separate prefix for the game. A passing check confirms the launcher, file and prefix are available. Gameplay still depends on Wine and the game. |
| Unavailable | The selected engine failed its checks. Open the information button for both reports, then choose the other engine or check again after fixing the problem. |

**Steam** opens the [Steam library](steam.md) for installed games, Windows PC lists, Remote Play and linked shortcuts. **Benchmark** measures the two bundled examples. Results from those examples cannot predict a retail game's frame rate.

The library normally selects Native ARM64 when it passes. On imported games your **Rate this engine** choices can change that preference. The launch card shows your ratings, each inspection result and the time to check both routes. If only Wine passes, the library selects Wine and requests confirmation before launch. Play checks the executable and engine again after confirmation. If either has changed, review the new result before starting.

After the native engine reports an unsupported Windows operation, the library remembers the affected game and engine build. If Wine is available, choose **Start with Wine** to begin a fresh session. Cancel is the default. Wine cannot recover unsaved native progress. You can still choose Native ARM64 to retry. See [launch recovery](launch-recovery.md) for the exact checks and limits.

## Add or remove a game

Choose **Add EXE** and select a trusted Windows EXE. ArmArc saves its path. Import and selection inspect the file without running it. Pressing Play on an imported game opens a confirmation dialog with the filename and engine. Games can access files on your Mac. A separate Wine prefix does not provide a security sandbox.

Use the information button for inspection results, recent launch output or **Show in Finder**. **Remove from library** clears the selected import and all its saved settings. It leaves the game's files, native cache and Wine prefix in place.

## Game settings for native play

For a game that passes the Native ARM64 check, open the information button or press Command-I, then choose **Game settings…**. Save applies the changes to the next native launch of that game. Cancel discards unsaved edits. You can change these settings while Wine is selected, but Wine ignores them.

| Setting | Behavior |
| --- | --- |
| Controller source | Off by default. Choose **Apple game controller** for a compatible gamepad already connected to macOS, or **Keyboard as gamepad** for a virtual controller in XInput slot 0. Games need XInput support to use these mappings. |
| Mute guest audio | Silences the game's [waveform output](audio.md) without changing system volume. Off by default. |
| Read-only asset folder | Empty by default. Choose a folder containing only files the game may read, review its physical path, then save. **Remove folder** and **Save** revoke access on the next launch and leave the files on disk. |

Keyboard mode keeps normal key input. WASD controls the left stick and IJKL the right. The arrow keys control the D-pad. Space, B, X and Y map to A, B, X and Y. Q and E are the shoulders, Shift and Control are the triggers, and Z and V click the sticks. Return sends Start and Backspace sends Back. See [XInput](xinput.md) for the complete mapping.

**The asset folder includes hidden files and subfolders.** Native Play asks before sharing it. The engine takes a read-only snapshot when the game starts. Choose a dedicated data folder without links. The snapshot allows 4,096 entries including directories, 32 MiB per file, 128 MiB overall and 16 path components. See [read-only game resources](win32.md#read-only-game-resources) for filename rules. Restart the game to see changed files.

The launcher sets `ARMARC_CONTROLLER` to `0`, `1` or `keyboard` and `ARMARC_MUTE` to `0` or `1` only during native Play. It sets `ARMARC_ASSETS` only if you chose a folder. Inspection, export and Wine receive none of these values.

## Export a local Mac app

Select a game that passes the Native ARM64 check. Open the information button or press Command-I and choose **Export Mac app…**. The action is available even if you selected Wine for play. Export always uses the native engine.

Choose a fresh .app name in the macOS save panel and review the source and destination before confirming **Export**. ArmArc refuses existing names, including symbolic links. If you close the library during an export, ArmArc lets the engine finish writing before it quits.

Only export a trusted executable you have permission to copy. The resulting app includes a copy of the EXE, translated code and ArmArc's native runtime for this Mac. It omits the selected asset folder, library settings, adjacent DLLs, save files and Wine prefix. Games that depend on additional files may fail to run. Export does not launch the game.

After a successful export, choose **Show in Finder** to locate the new app. If export fails, the launcher shows the engine's error.

## Display and keyboard

Two experimental graphics options are available for native play through the launcher's environment. [Drawable prefetch](presentation-bench.md) requires both `ARMARC_PRESENT_QUEUE=1` and `ARMARC_VSYNC=0` for a guest using immediate D3D9 presentation. [Native DXMT](dxmt-native.md) takes an absolute library path in `ARMARC_DXMT` for supported D3D11 programs. These options are off by default. Neither changes Wine settings.

**MetalFX 2×** saves the starting display mode for each native game. The default is nearest-neighbor scaling. In the game window, press Command-1 for nearest or Command-2 for MetalFX spatial scaling. These shortcuts change the current session. See [the window service](window.md) for display requirements and input limitations.

| In the library | Action |
| --- | --- |
| Up or Down | Select a game |
| Command-O | Add a game |
| Command-I | Show game details, plus settings and export when native translation is available |
| Command-R | Check compatibility again |
| Command-1 or Command-2 | Select Native ARM64 or Wine |
| Return | Play with the selected engine |
| Command-W or Command-Q | Close the library. During play, ArmArc asks before stopping the game. |

## Local data

The launcher stores up to 128 imported paths and the selected display, controller, audio and asset settings in `~/Library/Application Support/ArmArc/library.json`. Each imported game's settings follow its original path. Removing the import clears its settings. Built-in games retain theirs when the app moves. Earlier libraries keep existing paths and MetalFX choices, and start with no shared asset folder. If the file is malformed, ArmArc displays the built-in games and preserves the file. If another window updates the library, reopen ArmArc before trying to save further changes.

ArmArc passes paths as separate arguments to fixed executables in the installation. The child environment includes system paths, locale settings and selected ArmArc variables. Only a native Play request with MetalFX enabled gets `ARMARC_SPATIAL=1`. The library retains at most the last 16 KiB of combined output per process and limits each compatibility check to 20 seconds.

## Build and verify the launcher

Run `./scripts/desktop.sh` at the repository root on an Apple Silicon Mac to build and sign the complete `build/ArmArc.app` locally. The app includes both sample games. A development build can remember a verified local Wine installation. Build with `ARMARC_PORTABLE=1 ./scripts/desktop.sh` to omit that machine-specific path.

To build and test only the launcher, run the following commands.

```sh
./scripts/library.sh
(cd library && ../.tools/blood check && ../.tools/blood lint && ../.tools/blood test --engine native)
./bin/armarc-library --validate
./bin/armarc-library --snapshot build/library.png prism
./bin/armarc-library --snapshot build/aster.png aster
```

The direct app executable at `Contents/MacOS/ArmArc` resolves resources in `Contents/Resources`. The development launcher at `bin/armarc-library` resolves resources at the project root. Both work independently of the launching directory.

The script builds `bin/armarc-library` and `bin/ArmArc.icns`. Blood draws the icon at each size and macOS iconutil combines the images. The script runs the offscreen validator. It checks hit targets, route changes, the settings panel and folder picker, display preferences, literal child arguments, exit codes and timeout handling. It does not launch a game or read your saved library. Snapshots render ArmArc's own view with live inspection results for the chosen example.

For gameplay, the installation needs `bin/armarc-engine`, both built-in executables under `games/` and the two cover images under `library/art/`. The covers come from the two original games with their heads-up displays hidden. `bin/armarc` provides the extra file report. `bin/armarc-compat` checks and launches Wine. On a development machine, `./scripts/compat-setup.sh` installs the optional local Wine engine. The launcher also accepts `ARMARC_WINE` as an absolute path to an installed Wine executable.

### Test export without launching the game

Run `./scripts/library.sh --test-export` to exercise the complete export path. Each run creates a new `build/library-export-*` directory with a private home, library and native cache. The test imports a copy of Prism Run under a new name, checks the offscreen details and save panels, and exports it with the real engine. The test installation has no Wine helper. It checks that the selected asset stays out of the app and a duplicate destination is refused. It also verifies the app signature and compares the embedded EXE with the original. The command prints the resulting app path. The regular unit test command skips this opt-in check.

### Test native gameplay

The following optional checks click Play and open real game windows for three frames each. They use a separate cache, bypass your saved library and require the native engine and examples. Each check verifies the reported display mode and guest exit status.

```sh
export ARMARC_NATIVE_CACHE="$PWD/build/library-smoke-cache"
export ARMARC_FRAME_LIMIT=3 ARMARC_STATS=1
./bin/armarc-library --test-play prism
./bin/armarc-library --test-play aster --metalfx
```
