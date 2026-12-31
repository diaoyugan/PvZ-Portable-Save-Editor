# PvZ Portable Save Editor

English · [简体中文](README.zh-CN.md)

An offline save editor for [PvZ-Portable](https://github.com/wszqkzqk/PvZ-Portable), built with Swift and SwiftUI, featuring a native Liquid Glass interface.

## Features

### Player profiles

- Edit coins and adventure progress.
- Manage plant unlocks, shop purchases and consumable quantities.
- Edit minigame, puzzle and survival records.
- Manage achievements.
- Edit Zen Garden plants and their properties.
- Manage Stinky the Snail and its related states.

### Saved levels

- Edit sun and supported level counters.
- Browse the board, plants, zombies and other objects.
- Edit supported object positions, health and armor durability.
- Inspect scene information and object properties.

### File management

- Browse saves directly from the game's `userdata` folder.
- Edit working copies without immediately modifying the original files.
- Automatically back up saves before replacing them.
- Manage and restore backups.
- Import and export JSON for supported fields.
- Work entirely offline.

## Platforms and compatibility

The editor is currently available only on iOS 26.0 or later, with English and Simplified Chinese support.

Its save editing core, [SaveCore](SaveCore/), is a standalone, cross-platform Swift package.

PvZ-Portable runs on multiple platforms. Saves from other platforms may be transferred to an iPhone and edited if their formats are compatible.

PvZ-Portable 0.3.2 is the primary compatibility target. Compatibility with other game versions and platforms has not been fully verified.

Legacy level saves are not supported.

### Platform roadmap

The long-term goal is to provide a cross-platform save
editor powered by a shared SaveCore.

- [x] iOS / iPadOS
- [ ] Windows
- [ ] Linux
- [ ] Android

Ports to macOS (as I do not own a Mac for testing) and other platforms are welcome through community contributions.

If you are interested in porting the editor to another
platform, issues and pull requests are welcome.

There is currently no fixed release schedule for
additional platforms.

## Installation

Download an unsigned IPA from the available GitHub Actions build artifacts or Releases, if available.

Sign and install the IPA using a compatible sideloading tool, such as SideStore.
If you are unable to select a save folder when running the editor through LiveContainer, enable the Fix File Picker option in the app's LiveContainer settings and relaunch the editor.

## Usage

1. Completely close PvZ-Portable.
2. Back up the entire `userdata` folder.
3. Open the editor and select the game's `userdata` folder using the system file picker.
4. Select a player profile or saved level to edit.
5. Export a modified copy or save changes to the original file.
6. Reopen the game and verify the changes.

All edits remain in a working copy until explicitly saved.

Always keep an independent backup of your saves.

## Building

SaveCore can be built and tested independently using the Swift 6 toolchain.

```sh
cd SaveCore
swift build
swift test
```

The iOS application requires Xcode 26 and XcodeGen.

```sh
xcodegen generate --spec project.yml
```

Open the generated Xcode project to build the application, or run the **Build unsigned iPhone IPA** workflow in GitHub Actions.

## Credits and license

This editor is licensed under the [GNU GPL v3](LICENSE).

Its save formats and object identifiers are based on [PvZ-Portable](https://github.com/wszqkzqk/PvZ-Portable) by wszqkzqk (© 2026 Zhou Qiankang, [LGPL-3.0-or-later](https://github.com/wszqkzqk/PvZ-Portable/blob/0.3.2/LICENSE)).

The editor is an independent implementation and does not include the game, game assets or upstream save converters.

This project is not affiliated with or endorsed by the original game developers.