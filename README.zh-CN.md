# PvZ Portable Save Editor

[English](README.md) · 简体中文

一款离线使用的 [PvZ-Portable](https://github.com/wszqkzqk/PvZ-Portable) 存档编辑器。通过系统“文件”选择游戏的 `userdata` 文件夹，就能查看玩家档案和关卡存档。

- 查看冒险进度、植物解锁情况、成就和禅境花园。
- 修改金币和阳光，或点选棋盘上的格子，调整植物和僵尸的生命值。
- 导出存档副本、恢复备份，或通过 JSON 导入和导出数据。

修改会先保留在工作副本中，保存到原文件前会自动备份。**编辑前请完全退出游戏。**

## 运行平台与存档兼容性

**编辑器**目前仅提供 iOS 版本，需要 iOS 26 或更高版本，支持简体中文和英语。应用使用 Swift 和 SwiftUI 开发，存档编辑核心 [SaveCore](SaveCore/) 采用独立的跨平台架构，作为 Swift 包维护。

**存档来源**不限于 iOS。PvZ-Portable 支持多个平台，只要存档格式兼容，就可以将其他平台的存档传到 iPhone 上编辑。其他平台生成的存档仍需实际验证兼容性。

## 技术来源与许可

编辑器采用 [GNU GPL v3](LICENSE)。存档格式和游戏对象编号参考了 wszqkzqk 的 [PvZ-Portable](https://github.com/wszqkzqk/PvZ-Portable)（© 2026 Zhou Qiankang，采用 [LGPL-3.0-or-later](https://github.com/wszqkzqk/PvZ-Portable/blob/0.3.2/LICENSE)）。
