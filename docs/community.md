# MacNative community reports

A MacNative label reports what another project observed. ArmArc keeps it separate from local compatibility checks and performance measurements. An absent label means this snapshot has no matching report.

The [lookup](../library/community.blood) matches exact store and product ID pairs. The Steam library uses `community_hint(id)`. Other callers can use `community_store_hint(store, id)` with `steam` or `gog`. The table is compiled into the client. Looking up a report does not read a file, contact a server, install an engine or change launch settings.

| Store | Game | Evidence in this snapshot |
| --- | --- | --- |
| Steam | Left 4 Dead 2 | MacNative reports success with WineD3D. |
| Steam | Fable Anniversary | MacNative reports success with DXVK and WineCX 24.0.7. Wine 11 hung on startup. |
| GOG | The Witcher Enhanced Edition | Installation only. Gameplay is unverified. |
| GOG | Oblivion GOTY Deluxe | MacNative reports success with DXVK. |
| GOG | Oblivion GOTY | MacNative inferred the result from Deluxe. This edition was untested. |

## Source and maintenance

[MacNative contributors](https://github.com/sivikee/macnative/tree/b99df0d4e8c255215c0d6ed71db9e539a653aca9) published [compat/games.json](https://github.com/sivikee/macnative/blob/b99df0d4e8c255215c0d6ed71db9e539a653aca9/compat/games.json) under the repository's [GNU GPL v3](../vendor/macnative/LICENSE). ArmArc retains an [unmodified copy](../vendor/macnative/games.json) for auditing and tests. Its SHA-256 is `516b152976fd1c9889ac75d1c5d03a298a70ef93568b7fa161eb659223860b54`.

On 2026-12-29 ArmArc adapted the five records into a Blood table containing store, ID, status, graphics and engine. The table flags the report inferred from a different edition. Display labels use reviewed names and omit free text and launch options.

To refresh, pin a new upstream commit, check the license and schema, and review the notes for each changed record. Update the snapshot, projection, attribution, digest and expected labels together. Run `cd library && BLOOD_NO_VERDICT_CACHE=1 ../.tools/blood test --release -k community`. The [tests](../library/community_tests.blood) compare every projected field to the pinned JSON and check store isolation, duplicate IDs and unsupported settings.
