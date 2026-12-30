# PvZ Portable Save Editor

English · [简体中文](README.zh-CN.md)

An offline iPhone editor for **PvZ-Portable** player profiles and Portable V4 level saves. Built with Swift 6, SwiftUI and native Liquid Glass controls for iOS 26 or later. The app requires no account or server and includes no analytics, game artwork or Python runtime.

## Before editing

Quit the game completely and keep an independent copy of the entire `userdata` folder. Start with a duplicate, especially if you use a different game version or file provider.

1. In **Settings → Choose Folder**, select the game’s `Documents/userdata` folder in Files. Tap **Open** inside that folder. If the game directory is hidden, copy the files to a location you control using Files or Finder file sharing. **Import File** opens one file for export only.
2. Open **Players** or **Levels**. The editor uses `users.dat` to associate player names with `user<ID>.dat` and `game<ID>_<mode>.v4`. Preserve the filenames when returning a copy to the game.
3. Edit a working copy. For health, open **Board and objects**, choose a tile or a list entry, then tap **Apply**. Return to the save editor to commit changes.
4. **Export Copy** writes a separate file. Choose a new name or location. For a writable folder, **Save to Original → Back Up and Save** checks the source again, creates a backup, exchanges files and reads the result back. If the source changed, export your draft and refresh before deciding which version to keep. If safe replacement is unavailable, use export.
5. Relaunch the game and check the result. If verification failed or a conflict occurred during recovery, keep the game closed and check both the source and backups first.

**Settings → App language** offers System default, English and Simplified Chinese. The preference stays in the editor. It does not change the game, player names, save data or iOS file picker.

## Editing limits

| Data | Supported operations |
| --- | --- |
| Player profile | Set displayed coins from 0 to 999,990 in steps of 10. One stored unit represents ten coins. Inspect adventure progress, inferred unlocks, purchases, challenges, potted plants and achievements. |
| V4 level | Set sun from 0 to 9,990. Inspect mode, terrain, waves and occupants. Edit living plant or zombie body health from 1 through its existing maximum. |
| Board | Select stacked objects by tile. Zombie columns are estimates. Unmapped layouts use lists. Types, object IDs, object counts, waves and levels cannot be changed. |
| JSON | Export the current working copy, edit existing string values under `editable`, then import against the same unchanged working copy. Allowed fields depend on the save and include coins, consumable quantities, achievements or sun. Health is edited in the object view. |

JSON includes the **entire binary save**. Keep it private and preserve quoted integers, including timestamps. Imports reject mismatched source bytes, modified read-only values and unknown editable keys. The editor preserves unknown chunks, field order and trailing bytes. Validation cannot detect every inconsistent game state.

### Recovery and privacy

Open **Backups** in a clean editor for the same path. Selecting a backup loads it into the working copy for review. Save or export to complete recovery. **Settings → Manage backups** also exports and deletes individual backups. Files are grouped by source path, so moving a save can break the association. Local backups can disappear when the app is removed. Export important copies separately.

Only user-selected files and folders are accessed through iOS file APIs. A folder bookmark may expire. Select the folder again if needed. No container identifier or LiveContainer private API is required.

## Compatibility and verification

| Target | Evidence |
| --- | --- |
| PvZ-Portable 0.3.2 | Five private fixtures passed binary and JSON round trips. The tester confirmed in-game loading of edits and completed the 0.3.0 device checks. |
| PvZ-Portable 0.3.3 | Save-related source compared. Separate game loading and sample validation remain pending. |
| Legacy level `.dat` | Unsupported. No automatic migration. |

Version **0.3.1 (5)** adds editor-only language selection and strengthens recovery during concurrent writes. Repeat the [device checks](docs/compatibility.md) on this build before relying on it for the only copy of a save.

## Build and test

The independent [SaveCore](SaveCore/Package.swift) package uses Foundation and Swift Testing. On Windows, use a Swift 6 toolchain with the Windows SDK and Visual Studio C++ build tools. From the repository root run

```powershell
Set-Location SaveCore
swift build
swift test
Set-Location ..
```

The private fixture test is skipped when `Samples/0.3.2/` is absent. For a local comparison, place authorized copies of `users.dat`, `user1.dat`, `game1_1.v4`, `game1_26.v4` and `game1_70.v4` there. Use the reference checkout and Python with PyYAML only for this optional step.

```powershell
git clone https://github.com/wszqkzqk/PvZ-Portable.git PvZ-Portable
git -C PvZ-Portable checkout --detach 513bb71ec33466e96515f7ab2aec7d6157b606c9
python -m pip install PyYAML
python Tools/compare.py
```

The comparison checks converter contents against [pinned revisions](Tools/upstream.lock). Do not commit private saves, JSON exports, signing material or backups.

On Windows with Swift 6.4.4, a default Release test run discovered zero tests locally. For the additional optimized regression run, use `swift test -c release -Xswiftc -no-whole-module-optimization -Xlinker /OPT:NOREF` inside SaveCore. Check the reported test count. These flags apply only to the Windows test command.

[Windows CI](.github/workflows/test.yml) runs on pushes and pull requests. For an iPhone build, manually run [Build unsigned iPhone IPA](.github/workflows/build-ios.yml) in GitHub Actions. The macOS runner selects Xcode 26, checks the SDK, tests file replacement, generates the project from [project.yml](project.yml) with XcodeGen and builds arm64 Release. It checks the packaged languages and uploads the unsigned IPA as a workflow artifact. Extract the ZIP and sign the IPA with your own installation tool, such as SideStore. This workflow does not publish a release.

## Technical sources and licenses

- This editor is licensed under the [GNU General Public License v3](LICENSE). SaveCore is implemented in Swift. Foundation handles binary data, SwiftUI provides the interface, and CryptoKit hashes source paths for backup grouping.
- Save layouts, identifiers, board rules and reference converters come from [PvZ-Portable](https://github.com/wszqkzqk/PvZ-Portable) by wszqkzqk, copyright © 2026 Zhou Qiankang, [LGPL-3.0-or-later](https://github.com/wszqkzqk/PvZ-Portable/blob/e8c1431375c41d269badfdbfa0aee2d4f97a77ec/LICENSE). See the [source and revision notes](docs/upstream.md). The game and converters are not bundled.
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) is used to generate the build project. [PyYAML](https://github.com/yaml/pyyaml) supports the optional comparison. Neither is linked into the app.
- This is an independent utility. Game names and trademarks belong to their respective owners.

Research notes in Chinese cover the [binary format](docs/save-format.md), [player fields](docs/user-save-fields.md), [V4 fields](docs/v4-save-fields.md), [game enums](docs/game-enums.md) and [compatibility](docs/compatibility.md).
