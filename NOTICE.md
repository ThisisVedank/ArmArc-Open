# ArmArc

Copyright © 2026 ArmArc contributors

ArmArc's original code, documentation, artwork and test materials are licensed under the [GNU General Public License, version 3 only](LICENSE) (`GPL-3.0-only`). You may redistribute and modify them under those terms. ArmArc comes without any warranty, including the implied warranties of merchantability or fitness for a particular purpose.

## Third-party material in this repository

* **MacNative contributors.** [games.json](vendor/macnative/games.json) is an unmodified copy of the [MacNative compatibility database](https://github.com/sivikee/macnative/blob/b99df0d4e8c255215c0d6ed71db9e539a653aca9/compat/games.json) at revision `b99df0d4e8c255215c0d6ed71db9e539a653aca9`, under [GPLv3](vendor/macnative/LICENSE). On 29 December 2026 ArmArc contributors adapted the five reports for display in the [library](library/community.blood). They describe results in MacNative. See [community reports](docs/community.md) for the changes and attribution.
* **Blood development skill.** [The skill](.agents/skills/blood/SKILL.md) is copyright 2026 Anomaly and retains its [MIT license](.agents/skills/blood/LICENSE). It comes from the [Blood 0.0.25 distribution](https://github.com/anomalyco/blood/releases/tag/v0.0.25).

## Test programs and source

The checked-in Windows executables are builds of ArmArc's own examples and tests. The assembly sources are in [fixtures](fixtures), [holdouts](holdouts) and [winfixtures](winfixtures). Use [scripts/fixtures.sh](scripts/fixtures.sh), [holdouts/rebuild.sh](holdouts/rebuild.sh) or [winfixtures/rebuild.sh](winfixtures/rebuild.sh) to regenerate them. The C sources and build scripts for the games and graphics tests are beside their executables in [games](games) and [validation](validation). The compiled shaders have corresponding HLSL in [d11](validation/d11) and [d11sprite](validation/d11sprite).

## External software and distribution

[Setup](scripts/setup.sh) downloads Blood separately. [The engine lockfile](engine/package.lock) pins the Blood packages. For binaries containing Blood runtime or library code, retain its MIT notice and applicable third-party notices. The toolchain archive includes `LICENSE`, `THIRD-PARTY-NOTICES.md` and `UNICODE-LICENSE.txt`.

ArmArc's license grants no rights to redistribute games, store artwork, external launchers or optional runtimes obtained separately. See [integration notes](docs/reuse.md) for upstream projects and licenses.

For a downloadable binary release, include the license and notices. Offer the complete corresponding source alongside the binary at no extra charge. Include modifications, required dependencies, and build and installation scripts. Use a source archive or link to the exact [ArmArc revision](https://github.com/ThisisVedank/ArmArc) accessible to everyone who can download the binary.
