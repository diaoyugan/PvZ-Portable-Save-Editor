# PvZ Portable Save Editor

[English](README.md) · 简体中文

一款适用于 [PvZ-Portable](https://github.com/wszqkzqk/PvZ-Portable) 的离线存档编辑器，采用 Swift 和 SwiftUI 开发，使用原生 Liquid Glass 界面。

## 功能

### 玩家档案

- 修改金币和冒险模式进度。
- 管理植物解锁、商店购买记录及消耗品数量。
- 修改小游戏、解谜模式及生存模式记录。
- 管理成就。
- 编辑禅境花园中的植物及其属性。
- 管理蜗牛及其相关状态。

### 关卡存档

- 修改阳光及支持的关卡计数。
- 浏览棋盘、植物、僵尸及其他对象。
- 修改支持的对象位置、生命值及护甲耐久。
- 查看场景信息及对象属性。

### 文件管理

- 直接浏览游戏 `userdata` 文件夹中的存档。
- 通过工作副本进行编辑，不立即修改原始文件。
- 替换原始存档前自动创建备份。
- 管理及恢复备份。
- 支持通过 JSON 导入和导出可编辑字段。
- 完全离线运行。

## 平台与兼容性

编辑器目前仅支持 iOS 26.0 及更高版本，提供简体中文和英文界面。

存档编辑核心 [SaveCore](SaveCore/) 是独立的跨平台 Swift 软件包。

PvZ-Portable 支持多个平台。其他平台的存档在格式兼容的情况下，可以传输至 iPhone 并使用本编辑器进行修改。

目前主要适配 PvZ-Portable 0.3.2，其他游戏版本及平台的存档兼容性尚未得到完整验证。

不支持旧版关卡存档格式。

### 平台适配计划

本项目的长期目标是基于统一的 SaveCore，
提供跨平台存档编辑器。

- [x] iOS / iPadOS
- [ ] Windows
- [ ] Linux
- [ ] Android

欢迎社区贡献 macOS（由于本人没有可用于测试的 Mac 设备）及其他平台的移植版本。

如果你有兴趣将编辑器移植至其他平台，
欢迎提交 Issue 或 Pull Request。

其他平台暂时没有明确的发布时间表。

## 安装

从 GitHub Actions 构建产物或 Releases（如有）下载未签名的 IPA 文件。

使用 SideStore 等兼容的侧载工具自行签名并安装。
如果通过 LiveContainer 运行本编辑器时无法选择存档目录，请在 LiveContainer 中打开本应用的设置，启用「修复文件选择器」选项后重新启动应用。

## 使用方法

1. 完全退出 PvZ-Portable。
2. 备份整个 `userdata` 文件夹。
3. 打开编辑器，通过系统文件选择器选择游戏的 `userdata` 文件夹。
4. 选择需要修改的玩家档案或关卡存档。
5. 导出修改后的副本，或将修改保存至原始文件。
6. 重新打开游戏并确认修改结果。

所有修改均保留在工作副本中，直到主动保存。

请始终保留一份独立的存档备份。

## 构建

SaveCore 可以使用 Swift 6 工具链独立构建和测试。

```sh
cd SaveCore
swift build
swift test
```

iOS 应用需要 Xcode 26 和 XcodeGen。

```sh
xcodegen generate --spec project.yml
```

打开生成的 Xcode 项目进行构建，或在 GitHub Actions 中运行 **Build unsigned iPhone IPA** 工作流。

## 技术来源与许可

编辑器采用 [GNU GPL v3](LICENSE)。

存档格式和游戏对象编号参考了 wszqkzqk 的 [PvZ-Portable](https://github.com/wszqkzqk/PvZ-Portable)（© 2026 Zhou Qiankang，采用 [LGPL-3.0-or-later](https://github.com/wszqkzqk/PvZ-Portable/blob/0.3.2/LICENSE)）。

本编辑器为独立实现，不包含游戏本体、游戏资产或上游存档转换工具。

本项目与原游戏开发者无隶属关系，亦未获得其官方背书。