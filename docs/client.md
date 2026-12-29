# ArmArc library

[Client release and verification](release.md)

The Mac app opens on the game library. Select a cover to change the featured game. Press Command-F to search by title or Steam app ID. Use the heart to save a favorite. Favorites stay on this Mac. All games clears the active filter and search. Installed covers Steam installations on this Mac, including the default OneClick bottle, supported CrossOver bottles and MacNative’s installed records.

## Bring in games

* **Connect Steam** opens the installed Steam client, or Valve’s download page if Steam is missing. Sign in there and open your Steam library. Switch back to ArmArc and click the circular arrow beside search. ArmArc never asks for Steam credentials.
* **Import library** reads a JSON file exported from Valve’s [GetOwnedGames](https://partner.steamgames.com/doc/webapi/IPlayerService#GetOwnedGames) with `include_appinfo` enabled. This can add games that have never been installed. The file must include the response object, game count, IDs and names. The Steam Web API requires a key and access to the game list. ArmArc takes the completed response file only. Keep keys out of the file.
* **Import PC list** reads a [Windows PC export](steam.md). Each new import replaces the previous list of that type. A rejected import leaves it intact.
* **Add EXE** or Command-O opens the local file picker. ArmArc inspects the selected Windows executable before offering a launch. The sidebar shows the three most recent local entries. **View all** opens the complete local list. Choose **Steam** or press Command-S to return.

**Windows options** lets you pick a [CrossOver bottle](crossover.md) with Windows Steam. You can also [open MacNative](macnative.md) and select the title there. The label at the top of a cover, when present, comes from [MacNative’s reports](community.md).

If you manually added a Windows game to [Heroic](heroic.md), import the same EXE and choose **Open in Heroic**.

For a local EXE that already has a [OneClick profile](reuse.md), choose **Open in OneClick** to reuse its settings.

A Steam library JSON file can look like this.

```json
{"response":{"game_count":1,"games":[{"appid":123,"name":"Example"}]}}
```

ArmArc accepts up to 3,000 games per import and up to 8 MiB of JSON. It retains the title and numeric ID from each JSON record. **…** beside Steam offers to forget both lists, favorites and Steam links. This leaves game files and Steam data untouched.

## How complete is the library?

Discovery reads installation manifests at startup and when refreshed. When just one profile has a local library cache, ArmArc also looks up that profile’s cached game and demo IDs in Steam’s appinfo version 0x29. Multiple profile caches, unreadable data or an unknown file format can limit discovery. Cache entries may include demos or games you no longer own. A cover alone never adds a game. Artwork loads from local Steam files as you browse.

Identical IDs share a card. Installed titles take precedence over PC imports, then library imports, then cache entries. **Install via Steam** requests a Mac install. Steam checks availability and manages the download. Refresh after the download completes. For a game marked Windows only, ArmArc offers **Windows options**, **Remote Play** through Steam or lets you link a separate launcher with **Link app**. See [launch priority](steam.md). No account session, live license synchronization or Windows downloader runs inside ArmArc.

## Checks

Run `./scripts/desktop.sh`, `./scripts/steam-smoke.sh`, and `./scripts/library.sh --test-export`. In `library`, run `../.tools/blood test --release`. Tests cover list merging, native UI controls, filtering, malformed input, local persistence, app selection and EXE export. The smoke test uses a temporary home. It cannot verify real Steam sign-in, installation, streaming or game performance.
