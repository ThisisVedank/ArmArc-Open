# Reusing existing Mac gaming software

ArmArc's original work is licensed under [GPL-3.0-only](../LICENSE). The [project notices](../NOTICE.md) identify third-party material and its terms.

ArmArc includes a [snapshot of MacNative's compatibility reports](community.md). The client displays them as external observations. ArmArc implements its own integrations in Blood using file formats and launch links. The snapshot contains no launcher implementation, game assets or runtime binaries.

## OneClick profiles

If you have already added a non-Steam game to OneClick, choose **Add EXE** in ArmArc and select that same file. **Open in OneClick** appears beside the Mac app controls when there is exactly one matching profile. **Play** keeps the selected ArmArc engine. The two launch options can use different save locations.

ArmArc looks in the system and user Applications folders. It reads the local OneClick configuration file at `~/Library/Application Support/OneClick/config.json` only when checking an imported EXE with OneClick present. The file must be a regular file of at most 4 MiB. ArmArc compares the absolute file URL that Foundation creates for the local EXE against the manual game records. A different URL spelling, duplicate profile, invalid ID or unreadable configuration can hide the action. The configuration stays in OneClick.

After you confirm, ArmArc checks the executable digest, selected app path, profile ID and configuration digest again. A change cancels the request. ArmArc sends only a UUID to OneClick through its registered play URL. OneClick still controls the final launch and can run its configured arguments. The checks do not authenticate the other app or prevent changes after handoff. Only open trusted profiles.

The existing Steam integration uses a decimal Steam app ID and the default OneClick Steam bottle. Neither route installs OneClick or imports a Windows Steam game into a new bottle.

The interface was checked against OneClick commit `67cde381` using its [paths](https://github.com/boogiemaster7/OneClick/blob/67cde38166f7ae5957a2c8b5dd42605bac6cff74/Sources/OneClickKit/Persistence/AppPaths.swift), [manual game model](https://github.com/boogiemaster7/OneClick/blob/67cde38166f7ae5957a2c8b5dd42605bac6cff74/Sources/OneClickKit/Models/ManualGame.swift) and [link parser](https://github.com/boogiemaster7/OneClick/blob/67cde38166f7ae5957a2c8b5dd42605bac6cff74/Sources/OneClickKit/Launch/OneClickDeepLink.swift). The upstream parser accepted the Steam and manual URL formats in an isolated check. It is absent from the ArmArc build.

Run `../.tools/blood test --release` in `library` for the matching and command tests. Run `./scripts/library.sh --test-export` from the root for offscreen controls and local export. After packaging, `./scripts/steam-smoke.sh` checks Steam discovery with a simulated app. A live test still needs OneClick and an actual configured game. Verify that it opens the correct profile, honors the selected renderer and reaches gameplay.

## Reuse choices before distribution

| Component | Upstream terms | ArmArc approach |
| --- | --- | --- |
| [MacNative](https://github.com/sivikee/macnative/blob/b99df0d4e8c255215c0d6ed71db9e539a653aca9/LICENSE), [Heroic](https://github.com/Heroic-Games-Launcher/HeroicGamesLauncher/blob/3b573fbb6723b7bc84a4527b41dbe0fc36a42251/COPYING), [GameNative](https://github.com/utkarshdalal/GameNative/blob/d232ab35d7678638be4d5b12d76972fd02ea83c2/LICENSE) | GPLv3 | Study workflows. Before distributing a combined derivative, plan for GPL licensing of the whole covered work, applicable notices and corresponding source, or obtain separate rights. Translating code to Blood does not remove those obligations. |
| [OneClick](https://github.com/boogiemaster7/OneClick/blob/67cde38166f7ae5957a2c8b5dd42605bac6cff74/README.md#license) | LGPL 2.1 or later | Use the independently installed app through its public launch URLs. |
| [DXMT](https://github.com/3Shain/dxmt/blob/f9bff574266e135291e00099de2268738b1f72ce/LICENSE) | LGPL 2.1 or later | Keep the [optional native library](dxmt-native.md) separate. The pinned license differs from the zlib label in MacNative's credits. |
| [DXVK](https://github.com/doitsujin/dxvk/blob/master/LICENSE) | zlib/libpng | Candidate for graphics work. Preserve the license notice in source, identify alterations and credit the original authors. Verify Mac fork terms separately. |
| [MoltenVK](https://github.com/KhronosGroup/MoltenVK/blob/main/LICENSE) | Apache 2.0 | Candidate for Vulkan support. Check applicable notices, retain attribution, mark changed files and include the license when distributing. |

For any bundled component, record the exact revision, file-level exceptions, patches, license texts and source delivery plan. For LGPL libraries check modification and relinking rights, including whether the user can replace a shared library. Review Apple's terms separately for GPTK and D3DMetal. No upstream open-source license grants rights to redistribute proprietary frameworks or store assets.
