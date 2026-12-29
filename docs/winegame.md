# OpenTTD save, resume and rendering through Wine

ArmArc's Wine helper ran the official Windows x64 build of OpenTTD 16.0 on an M4 Pro with macOS 26.5.1 and Wine Devel 11.23. The native inspector reported 345 imports across 14 DLLs and exited with code 4 because the executable uses thread-local storage initialization.

The [driver](../validation/winegame/check.sh) calls `armarc-engine inspect`, checks Wine availability and the fresh prefix through `armarc-compat status`, then explicitly uses `armarc-compat run` for each launch. This exercises the same helper the library uses. It does not test the launcher UI, automatic recovery, audio, controller input or frame rate.

See the [same-Mac timing comparison](openttd-timing.md) for the native Mac and Windows builds.

## Reproduce on macOS

Build ArmArc's command-line tools with [the build script](../scripts/engine.sh) and install Wine with [the optional setup script](../scripts/compat-setup.sh). Run from the project root.

```sh
./validation/winegame/check.sh --run
```

The script downloads about 15 MiB and verifies both upstream archive hashes and the game executable hash. Each run keeps a private directory under `build/winegame-*` with its own Wine prefix, game, saves, host metadata, inspection, per-launch logs and verdict. Allow about 400 MiB per run plus build caches. Use `--inspect` for static checks without launching Wine, or `--verify /absolute/path/to/openttd-16.0-windows-win64` to check an existing run's five saves without downloading anything.

Use [windows.ps1](../validation/winegame/windows.ps1) alongside [openttd.cfg](../validation/winegame/openttd.cfg) in a standard, non-elevated Windows PowerShell session for the native Windows comparison. The script prints the date and tick fields as 14 hexadecimal bytes and the SHA-256 of each saved map. It leaves its output under the temporary directory it prints.

## What counts as a pass

The game uses its own [null video driver](https://github.com/OpenTTD/OpenTTD/blob/16.0/src/video/null_v.cpp) with sound and music disabled. It creates a 256 by 256 world from seed 1201234 starting in 1950. The first process saves after 7,500 simulation ticks. Two fresh processes each load that initial save and advance 500 more ticks. Two separate controls each run for 8,000 ticks from world generation without reloading.

The [Blood verifier](../validation/winegame/verify/main.blood) checks the uncompressed save header, map size, terrain height hash and [date table](https://github.com/OpenTTD/OpenTTD/blob/16.0/src/saveload/misc_sl.cpp) layout for this exact release and configuration. It checks the clock and world ID across saves, requires separate IDs for the fresh controls and compares the map chunks from byte 550 up to byte 787093 exclusive. The clock already includes 1,280 ticks of world generation. A process exit alone cannot pass.

## Mac evidence on 29 December 2026

| Save | Tick counter | Calendar day and fraction | SHA-256 of map chunks |
|---|---:|---|---|
| First | 8,780 | 712324 + 26/74 | `3ee7c128dd6c090472b43466e83893711db55dfa9debe0dc17192d33ca4a9473` |
| Both reloads | 9,280 | 712331 + 8/74 | `90812667c67bc646ba7a3136dc56cca84d9639dd6a5c9bf8ce063cabf320018b` |
| Both continuous runs | 9,280 | 712331 + 8/74 | `e3d48c09fc20f0a19f4543246d2977a1871fea6319bea0831ff450045bb147fe` |

The reloads preserved the original world ID. Each pair reproduced its own map exactly. The two paths reached the same calendar date and tick count but produced different map hashes. The verifier reports this distinction as `resumed_matches_continuous=false`. An accepted result establishes repeatability within each path. It does not establish identical simulation state across the two paths.

The [Windows IdeaPad run](../validation/winegame/windows-results.txt) matched every Mac map hash, clock value and initial-world ID comparison. In particular, Windows also produced the same difference between the two paths. We reproduced all five map hashes on a second private Wine prefix.

Wine logged OLE and setup warnings on initial prefix creation, and a disabled menu builder warning on subsequent launches. Check the retained logs when investigating a failure.

## Optional graphics test

Run `./validation/winegame/check.sh --graphics` on macOS or `./validation/winegame/windows.ps1 -Graphics` on Windows to open a silent game window briefly. This uses a different seed for a coastal town. OpenTTD simulates 8,840 ticks headlessly, saves, then reopens that game with its Win32 GDI driver and 32-bit software blitter. A startup script requests the [game's own viewport and map screenshots](https://github.com/OpenTTD/OpenTTD/blob/16.0/src/screenshot.cpp) and schedules an exit on the next calendar month. No desktop capture or keyboard simulation is involved.

The [Blood pixel check](../validation/winegame/verify/pixels.blood) expects two 1280 by 960 BMPs. It requires at least one million matching interior pixels, 64 colors, substantial green and blue areas, and a visible difference in the toolbar strip. The script keeps the original files and writes PNG copies under `openttd-16.0-windows-win64/screenshot/` in the run directory.

### Original runs with automatic display settings

The graphics sequence ran in each of the two existing private prefixes. Both produced identical viewport files and identical map files. The viewport showed a town, roads, a stadium, the coastline, the toolbar and the date. The check counted 1,102,750 matching interior pixels, including 496,942 green and 547,894 blue pixels. There were 56,247 differences along the toolbar strip. Passing the map twice instead of supplying the viewport failed the toolbar check.

| Windows game output through Wine | SHA-256 |
|---|---|
| `armarc-screen.bmp` | `24012b52558f86628a5b5f6379e4d0e14373a4e898ec852dc5461bdbf3bca313` |
| `armarc-map.bmp` | `6fae887e5782e362d0e7a65828adc89d82341dfc4477aa3fcf848e614803c6f4` |

These images confirm that OpenTTD rendered the scene internally. They cannot establish what the macOS compositor displayed or how quickly the game responded to input. The first Windows graphics run reproduced the map state but the BMPs differed. Comparing 40-row bands from the bottom, the differences appeared in rows 320 to 399 for both images and 0 to 39 for the viewport.

### Repeat with matched graphics settings

We repeated the test with OpenTTD's sprite font enabled, interface scale 100% and US English. Both the Windows laptop and the Windows build through Wine on the M4 Pro produced **byte-identical BMP files**. Each file was 3,686,454 bytes. In each pair the toolbar differed at 15,772 pixels, with 1,102,751 matching interior pixels, including 497,303 green and 547,891 blue. These are comparisons of the viewport with the map on each system. The cross-platform check uses full-file hashes.

| File | SHA-256 on both systems |
|---|---|
| `armarc-screen.bmp` | `0d68898c981bd31f39adfd7e5de54f2cba4770b9c3e01567e0a9fa995e6908b2` |
| `armarc-map.bmp` | `f46a11c8827c0b594f13fe6ef0f2256f666c712d5a04d8a57b8d2dc1b08c35a9` |

Both drivers now set those options and check [the same reference hashes](../validation/winegame/frames.sha256). Keep this file alongside the Windows script and config. The Windows output includes `same_world=False` in graphics mode because that mode creates a fresh world without the save and reload comparison. This isolates the difference to the settings tested as a group. No single setting was established as the cause.

### Pinned upstream downloads

* [OpenTTD Windows x64 16.0](https://cdn.openttd.org/openttd-releases/16.0/openttd-16.0-windows-win64.zip)
* [OpenGFX 8.0](https://cdn.openttd.org/opengfx-releases/8.0/opengfx-8.0-all.zip)

No third-party binaries, game assets or saves are included in the project.
