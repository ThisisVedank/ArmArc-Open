# Steam, shortcuts and Windows games

The goal is to open an installed game with its existing client and choose a runtime for standalone Windows executables. No credentials, games, saves or client runtimes are bundled. You control installation and sign-in in the original clients.

## Try the Mac app

Build with `./scripts/desktop.sh` on Apple Silicon. For the optional Wine route run `./scripts/compat-setup.sh` before packaging. Open `build/ArmArc.app`. This is a locally signed development build. Portable builds omit the local Wine path.

ArmArc starts in the [game library](client.md). From a local game, choose **Steam** or press Command-S. Refresh scans the current Mac user's Steam library and library folders, including mounted volumes. The Windows client in an installed OneClick app's default Steam bottle is also detected. ArmArc reads installed manifests and can display artwork already cached by Steam on this Mac. Sign-in, ownership checks and downloads stay in Steam.

To add a Windows PC list run the following in Windows PowerShell inside the project folder.

```powershell
.\scripts\Export-ArmArcSteam.ps1 -OutputPath "$HOME\armarc-steam.tsv"
```

Transfer the TSV to your Mac and choose **Import PC list**. Preview it before sharing. It contains app IDs, build numbers and titles. This is a snapshot of installed apps. It can include software other than games. Importing a new list replaces the PC rows. The **…** menu by Steam offers to remove both imported lists, favorites and Steam shortcuts while leaving the original files in place.

The Windows exporter requires the installed flag and a positive SizeOnDisk value. It skips known utility IDs, missing fields and some titles containing control characters, account IDs or paths. Review the list before sharing. Files with unusually long titles or oversized metadata may be omitted. The exporter refuses to write more than 3,000 entries.

The format is UTF-8 text without a BOM, with the header `ARMARC-STEAM-1` followed by three tab-separated fields per line. Accept at most 3,000 records and 2 MiB. Every app ID must be a unique positive decimal uint32. Only the numeric app ID is used to form a URL. A PC export cannot name a program or pass launch flags. Malformed replacements leave the previous list intact.

| First matching condition | Action |
|---|---|
| You linked a specific local .app for this game | Open the shortcut after showing its path. Use Unlink app to restore automatic selection. |
| The Mac Steam library lists this game as installed | Request `steam://run/ID` through Steam for Mac. |
| Installed OneClick and a matching Windows Steam manifest in its default bottle | Request `oneclick://play/steam/ID` through OneClick. |
| Installed in CrossOver or MacNative, or Steam metadata lists Windows only | Offer **Windows options** for [CrossOver](crossover.md) and [MacNative](macnative.md). Remote Play is separate when Mac Steam is present. |
| Other uninstalled games | Offer a Steam installation request. Check the store for Mac support and free space first. |
| No compatible client or link | Leave launch disabled. |

**Remote Play…** opens the selected game in the Steam client so you can choose the PC under Play or Install and select Stream. If Steam opens at the library home, select the title there. [Steam Remote Play](https://store.steampowered.com/remoteplay/) requires a reachable host, the right account and support from Steam. The PC runs the game and sends video and audio to the Mac. The list cannot tell if the PC is online. ArmArc never starts a stream or pairs devices automatically.

The Mac manifest takes priority if both copies exist. Steam reports installation through the FullyInstalled flag, which can coexist with a pending update. Steam can refuse an install, request an update or need a login. A successful request never earns a gameplay rating. Relocated OneClick bottles and other launchers can use an existing game-specific .app shortcut. The local app picker is separate from the PC import.

## Standalone Windows games

Use **Add EXE** with a trusted game. Keep its folder intact. ArmArc checks translation and the Wine helper separately. The card measures time spent reading the executable and engine digests and checking both routes on your Mac. This excludes compilation, shader work, prefix creation and playing the game. An available engine passed its preliminary checks. Gameplay remains unverified until tested. Open the information button for direct DLL names and architecture checks. A missing local module may be provided by the operating system. This check cannot resolve delayed imports or validate a whole game. Wine runs the original binary with a private prefix and its original working directory. Wine can load the game's own DLLs. ArmArc has no interface for transferring a running process or intercepting individual calls through Wine. See [launch recovery](launch-recovery.md).

**Link Mac app…** attaches an existing Mac port or a game-specific launcher shortcut to the selected EXE. **Open Mac app** opens that application independently after confirmation. It does not forward any path or game arguments. Play still runs the Windows executable. The two versions may keep separate saves. Unlinking or removing the import keeps the app on disk. The CLI equivalent is `--link-app /path/to/Game.exe "/Applications/My Game.app"` after importing the EXE.

Select **Rate this engine** to record Playable, Limited or Broken after testing a game. The next check prefers Playable, then Limited, then unrated, then Broken among available routes. Ties favor ArmArc except for [recorded runtime failures](launch-recovery.md). These are your local observations. Launching a game or exiting cleanly never assigns a rating. Clear resets the selected route. Ratings are scoped to the path and executable digest and the selected engine digest. Wine includes the launcher helper and Wine loader. Changes to other DLLs, game assets, OS or settings can still make a rating obsolete. The library database stays in `~/Library/Application Support/ArmArc/library.json`. Older builds may not retain new fields.

## Verification

```sh
./scripts/desktop.sh
./scripts/steam-smoke.sh
./scripts/library.sh --test-export
bin/armarc-library --validate
bin/armarc-library --steam-list
bin/armarc-library --snapshot "$PWD/build/steam.png" steam
```

The library command also supports `--import-steam FILE.tsv`, `--import-steam LIBRARY.json` and `--import-exe FILE.exe`. Both update your saved library and never start a game. The snapshot target `imported` checks the first imported EXE and prints the selected engine. Snapshots can include your game titles or paths. Do not publish them without checking.

On Windows, run `./scripts/Test-ArmArcSteam.ps1 -RequireInstalled`. Six groups passed on Windows PowerShell 5.1 on the IdeaPad. PowerShell 7 is untested. The Mac smoke test uses an isolated home and dummy manifests, verifies replacement and recovery, and renders offscreen. It does not open external clients.

Release criteria for this development build include rejecting malformed imports without data loss, correct precedence for duplicate app IDs, offline UI clicks, independent Windows behavior for [a helper DLL](../validation/thread-local/README.md) and [a complete Windows game simulation](winegame.md). See [the warm cache measurements](cache-timing.md). Live Steam Remote Play, OneClick launches, retail game frame times and input latency require separate tests.

## Upstream interfaces

* [OneClick's registered URL scheme](https://github.com/boogiemaster7/OneClick/blob/67cde38166f7ae5957a2c8b5dd42605bac6cff74/Resources/Info.plist.template#L29-L42) and [default Steam bottle location](https://github.com/boogiemaster7/OneClick/blob/67cde38166f7ae5957a2c8b5dd42605bac6cff74/Sources/OneClickKit/Persistence/AppPaths.swift)
* [Steam launch protocol](https://partner.steamgames.com/doc/api/steam_api#SteamAPI_RestartAppIfNecessary)
* [Wine DLL loader](https://github.com/wine-mirror/wine/blob/wine-11.23/dlls/ntdll/loader.c)

These integrations use external clients. No third-party launcher implementation is vendored.
