# PvZ Portable Save Editor

English · [简体中文](README.zh-CN.md)

An offline save editor for [PvZ-Portable](https://github.com/wszqkzqk/PvZ-Portable). Select the game’s `userdata` folder in Files to browse player profiles and saved levels.

- View adventure progress, plant unlocks, achievements and your Zen Garden.
- Adjust coins and sun, or tap a tile on the board to edit a plant’s or zombie’s health.
- Export a copy, restore a backup or import and export JSON.

Changes stay in a working copy until you save. The editor backs up the original before replacing it. **Quit the game before editing.**

## Platforms and save compatibility

**Editor** — Currently available only on iOS 26 or later, in English and Simplified Chinese. The app uses Swift and SwiftUI. Its save editing core, [SaveCore](SaveCore/), is a standalone, cross-platform Swift package.

**Save files** — PvZ-Portable runs on multiple platforms. You can transfer saves from another platform to your iPhone and open them in the editor if the format is compatible. Compatibility with saves from other platforms still needs testing.

## Credits and license

This editor is licensed under the [GNU GPL v3](LICENSE). Its save formats and object identifiers are based on [PvZ-Portable](https://github.com/wszqkzqk/PvZ-Portable) by wszqkzqk (© 2026 Zhou Qiankang, [LGPL-3.0-or-later](https://github.com/wszqkzqk/PvZ-Portable/blob/0.3.2/LICENSE)).
