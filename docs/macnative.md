# MacNative library discovery

Install a release build of MacNative in `/Applications` or `~/Applications` and sync Steam there. ArmArc reads `~/Library/Application Support/MacNative/library.json` when it finds the app. If both locations contain MacNative, the system installation takes precedence. Use **Open MacNative** and select the game there to install or play.

**Installed** means MacNative last recorded the Steam game as installed. The game files may have moved since then. Other known Steam titles come from records marked `notInstalled`. Discovery cannot verify ownership, compatibility, game build or platform. It never starts a download or a game.

ArmArc reads only the library file for game data. It keeps the title, matching Steam app ID and installation state. It ignores other stores, file paths, launch arguments and settings. It leaves account files, login sessions and credentials alone. If an ID appears twice, an installed record takes precedence.

The importer checks for a bundle with a property list and MacNative binary, skips symlinked paths, and rejects unreadable, malformed or oversized files. The limits are 8 MiB and 3,000 distinct titles, with installed games first. Portable builds and custom data roots are unsupported. ArmArc skips bundles with a portable data marker and never follows a custom data path.

## Source format

The reader follows MacNative revision `b99df0d4e8c255215c0d6ed71db9e539a653aca9`. The [build script](https://github.com/sivikee/macnative/blob/b99df0d4e8c255215c0d6ed71db9e539a653aca9/scripts/build.sh) defines the app layout. [Paths.swift](https://github.com/sivikee/macnative/blob/b99df0d4e8c255215c0d6ed71db9e539a653aca9/Sources/MacNative/Core/Paths.swift#L9-L39) selects the library location. [AppState.swift](https://github.com/sivikee/macnative/blob/b99df0d4e8c255215c0d6ed71db9e539a653aca9/Sources/MacNative/App/AppState.swift#L154-L160) persists the array of [Game records](https://github.com/sivikee/macnative/blob/b99df0d4e8c255215c0d6ed71db9e539a653aca9/Sources/MacNative/Core/Models.swift#L22-L38).
