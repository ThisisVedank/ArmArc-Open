# ArmArc client 0.5

This release lets a player choose the client for each game in one Mac library. It ships as [GPLv3 source](../LICENSE). Read the [notices](../NOTICE.md) before redistributing builds.

## What to try

1. Build on Apple Silicon with macOS 15 or later and Apple command line tools. Run `ARMARC_PORTABLE=1 ./scripts/desktop.sh` and open `build/ArmArc.app`. macOS signs this build locally.
2. [Connect Steam or import a list](client.md). Refresh to see Mac games, the default OneClick library, Windows Steam in standard CrossOver bottles and Steam titles known to MacNative. One Steam ID gets one card. The Installed filter excludes games known only from a catalog.
3. Choose **Windows options**. Pick a [CrossOver bottle](crossover.md) to ask Windows Steam to install or play. Alternatively, [open MacNative](macnative.md) and select the title there. If the apps are missing, the menu offers setup links. Each client handles login, licenses and downloads.
4. Use **Add EXE** for local games. A matching manual [Heroic](heroic.md) or [OneClick](reuse.md) profile gives an extra launch option. The existing ARM64 and Wine checks remain separate.
5. Treat [community hints](community.md) as reports from another launcher. This snapshot has two Steam reports and three GOG records. The Steam UI only displays exact Steam matches. The reports never change launch flags.

## Checks

Run these commands from a clean checkout on a Mac.

```sh
ARMARC_PORTABLE=1 ./scripts/desktop.sh
(cd library && ../.tools/blood check && ../.tools/blood lint && ../.tools/blood test --release)
./scripts/steam-smoke.sh
./scripts/library.sh --test-export
```

The build checks the app signature and AppKit controls offscreen. The smoke test uses a temporary home and synthetic manifests to check discovery, deduplication and persistence. The export test supplies a private engine and runs the case skipped by the general suite. No test requires a store account.

For live acceptance, use a game you own. Check that the selected client opens the right title, completes installation, reaches gameplay and can reload a save. Quit, refresh and confirm the card and Installed filter agree. Repeat after an update. Measure frame times and latency separately against the same game and settings.

## Limits

External launch requests leave ArmArc. They give no proof of gameplay, speed or anti-cheat support. ArmArc does not provide automatic fallback inside a running game. The custom ARM64 engine still supports a limited subset of Windows games. The release includes no commercial games, sign-in sessions, third-party launchers or Wine binaries.
