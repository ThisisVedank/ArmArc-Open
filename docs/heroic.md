# Open a local Windows game in Heroic

In Heroic, use **Add Game** to register a Windows EXE. Import the same EXE in
ArmArc and select it. When ArmArc finds exactly one matching profile, you can
open it in Heroic. Confirm only if you trust that profile. Heroic controls the
runner, launch options, and saves. A successful handoff means macOS accepted
the request. It does not verify that the game started or ran correctly.

ArmArc looks for `Heroic.app` in `/Applications` or `~/Applications` and reads
only Heroic's local sideload catalog at
`~/Library/Application Support/heroic/sideload_apps/library.json` (up to 8 MiB).
The Windows entry must be installed and point to the exact absolute path of the
selected file. Ambiguous, missing, or malformed entries, web apps, and profiles
with a separate launch URL are ineligible. Store-managed games such as Epic,
GOG, and Amazon titles are outside this integration.

After confirmation, ArmArc checks that the app path, ID, and catalog digest
still match. It asks `/usr/bin/open -a` to send the selected Heroic app a
`heroic://launch/sideload/<id>` URL. The ID can contain ASCII letters, digits,
hyphens and underscores. ArmArc passes no EXE path, arguments, or credentials
in the URL. Changes to Heroic's separate settings are under Heroic's control.

## Upstream references

The [catalog location](https://github.com/Heroic-Games-Launcher/HeroicGamesLauncher/blob/3b573fbb6723b7bc84a4527b41dbe0fc36a42251/src/backend/storeManagers/sideload/constants.ts),
[entry format](https://github.com/Heroic-Games-Launcher/HeroicGamesLauncher/blob/3b573fbb6723b7bc84a4527b41dbe0fc36a42251/src/backend/storeManagers/sideload/library.ts#L36-L86),
and [launch protocol](https://github.com/Heroic-Games-Launcher/HeroicGamesLauncher/blob/3b573fbb6723b7bc84a4527b41dbe0fc36a42251/src/backend/protocol.ts#L78-L116)
come from Heroic's implementation. The catalog is an internal format and may
change. ArmArc neither bundles Heroic nor writes to its library.

Run `../.tools/blood test --release -k Heroic` from `library/` to exercise the
handoff with synthetic files. These tests do not launch Heroic.
