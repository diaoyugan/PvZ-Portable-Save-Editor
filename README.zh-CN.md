# PvZ Portable Save Editor

[English](README.md) · 简体中文

一款在 iPhone 上离线使用的 [PvZ-Portable](https://github.com/wszqkzqk/PvZ-Portable) 存档编辑器。通过系统“文件”选择游戏的 `userdata` 文件夹，就能查看玩家档案和关卡存档。

- 查看冒险进度、植物解锁情况、成就和禅境花园。
- 修改金币和阳光，或点选棋盘上的格子，调整植物和僵尸的生命值。
- 导出存档副本、恢复备份，或通过 JSON 导入和导出数据。

修改会先保留在工作副本中，保存到原文件前会自动备份。**编辑前请完全退出游戏。**

使用 Swift 和 SwiftUI 开发，支持 iOS 26 及以上版本，提供简体中文和英语界面。

## 技术来源与许可

编辑器采用 [GNU GPL v3](LICENSE)。存档格式和游戏对象编号参考了 wszqkzqk 的 [PvZ-Portable](https://github.com/wszqkzqk/PvZ-Portable)（© 2026 Zhou Qiankang，采用 [LGPL-3.0-or-later](https://github.com/wszqkzqk/PvZ-Portable/blob/0.3.2/LICENSE)）。
