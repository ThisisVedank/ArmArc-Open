# Windows Steam in CrossOver

ArmArc can send a Steam game ID to an existing [CrossOver for Mac](https://www.codeweavers.com/support/docs/crossover-mac/index) bottle. CrossOver and Windows Steam are separate installations. Steam manages login, ownership, downloads, updates and launch. The game runs in CrossOver with that bottle’s settings and saves.

## Use it

1. Install Windows Steam in a CrossOver bottle and sign in through Steam. Choose a bottle you trust.
2. Refresh the Steam library in ArmArc. Games already installed in that bottle’s primary Steam library appear alongside your other games.
3. Select a game and open the Windows options. Choose **Install** or **Play** for the bottle you want, then select **Continue**.
4. Finish any prompts in Windows Steam. After downloading a game, refresh ArmArc to see **Play**.

A successful request means CrossOver accepted the command. Download completion, game compatibility and frame rate require separate checks. A game installed in one bottle can still show **Install** in another.

## What ArmArc reads

ArmArc looks for `CrossOver.app` in `/Applications` and then `~/Applications`. It checks for the bundled `Contents/SharedSupport/CrossOver/bin/cxstart` launcher and searches the [default bottle directory](https://support.codeweavers.com/en_US/common-actions/change-the-bottle-directory-in-crossover-mac) at `~/Library/Application Support/CrossOver/Bottles`. Each bottle needs a nonempty `cxbottle.conf` and a Windows Steam executable under `drive_c/Program Files (x86)/Steam` or `drive_c/Program Files/Steam`.

The CrossOver route reads only game manifests in that Steam folder’s `steamapps` directory. It skips external libraries, custom bottle locations and linked bottle directories. It leaves Steam account files alone. Custom CrossOver bottle paths can change which bottle CrossOver resolves by name. Use the default bottle location for this integration.

ArmArc passes the bottle name and a [Steam URI](https://developer.valvesoftware.com/wiki/Steam_browser_protocol) as separate arguments to [CrossOver’s launcher](https://www.codeweavers.com/compatibility/crossover/forum/half-life-2/?forumcurPos=50%3Bmsg%3D7237%3Bmsg%3D29255%3Bmsg%3D7422). A matching manifest with the FullyInstalled flag selects `steam://run/<id>`. Otherwise ArmArc requests `steam://install/<id>`. Only a decimal Steam app ID enters the URI. ArmArc never evaluates a shell command from a game list.

## Verification

Run `../.tools/blood test --release -k CrossOver` from `library`. These in-memory tests check discovery, selection and command construction without starting Steam.

For a live check, use a game you own in a test bottle. Verify that the install prompt opens in Windows Steam, refresh after the download, and confirm that Play launches the same game in that bottle. Check that Steam on macOS stays closed. Repeat with another bottle where the game is absent and confirm that ArmArc still offers Install there.
