# PvZ Portable Save Editor

[English](README.md) · 简体中文

这是一款供 iPhone 使用的离线存档编辑器，支持 PvZ-Portable 玩家档案和 Portable V4 关卡存档。应用使用 Swift 6、SwiftUI 和系统原生 Liquid Glass 控件，要求 iOS 26 或更高版本。无需账号和服务器，不收集使用数据，也不包含游戏美术资源或 Python 运行环境。

## 第一次编辑

请完全退出游戏，并将整个 `userdata` 文件夹另存一份。第一次使用或更换游戏版本、文件提供者后，建议先用副本测试。

1. 从 **设置 → 选择文件夹** 进入系统文件选择器，找到游戏的 `Documents/userdata`，进入该目录后点“打开”。如果看不到游戏目录，可以通过“文件”或 Finder 文件共享将存档复制到自己能够访问的位置。单独导入文件时只能导出副本。
2. 进入 **玩家档案** 或 **关卡存档**。编辑器根据 `users.dat` 中的编号，将玩家名称与 `user<ID>.dat` 和 `game<ID>_<模式>.v4` 关联。将副本放回游戏时请使用原文件名。
3. 修改会先保留在工作副本里。要调整生命值，请进入 **棋盘与对象**，从格子或列表选择对象，输入数值并点“应用”，再返回关卡详情。
4. 选择 **导出副本** 时请使用新的位置或文件名。如果目录允许安全替换，可以点 **保存到原文件 → 备份并保存**。编辑器会重新核对源文件，创建备份，交换文件并读回验证。如果源文件已变化，请先导出当前修改，再刷新列表并核对两个版本。文件提供者不支持安全替换时，请使用导出方式。
5. 重新进入游戏核对结果。如果保存后无法确认文件状态，或恢复期间又发生写入，请先保持游戏关闭，检查源文件和备份后再继续。

可在 **设置 → 界面语言** 中选择跟随系统、简体中文或英语。偏好保存在编辑器内，不改变游戏语言、玩家名称、存档内容或系统文件选择器的语言。

## 可编辑范围

| 数据 | 支持的操作 |
| --- | --- |
| 玩家档案 | 编辑游戏显示的金币，范围为 0 至 999,990，必须是 10 的倍数。存档里的 1 单位对应游戏中的 10 金币。可查看冒险进度、推算的植物解锁状态、购买及挑战记录、盆栽和成就。 |
| V4 关卡 | 编辑阳光，范围为 0 至 9,990。可查看游戏模式、地形、波次及对象。存活植物和僵尸的本体生命值可设为 1 至当前上限。 |
| 棋盘 | 可选择同一格内的多个对象。僵尸所在列按横坐标估算。无法可靠绘制的布局使用列表显示。不允许替换类型、修改编号、增删对象、修改波次或跳关。 |
| JSON | 导出当前工作副本，只修改 `editable` 中已有的字符串值，再导入到导出时的同一份工作副本。可修改项因存档而异，包括金币、消耗品数量、成就或阳光。生命值请在对象详情中修改。 |

JSON 包含**完整二进制存档**，请妥善保管。保留整数字符串的引号，避免时间戳等数值丢失精度。来源字节不一致、只读值被改动或可编辑字段中出现未知键时，导入会被拒绝。编辑器保留未知块、字段顺序和尾部字节。通过结构校验并不能保证所有游戏状态都合理。

### 备份与隐私

在没有未保存修改时，打开原路径对应存档的 **备份**，选择时间即可把备份载入工作副本。确认后再保存或导出。**设置 → 管理备份** 可以单独导出或删除备份。备份按来源路径分组，移动文件可能导致关联失效。卸载应用前请将重要备份另存到其他位置。

应用通过 iOS 文件接口访问用户授权的文件或文件夹。目录授权过期时请重新选择。编辑器不依赖固定的应用容器编号或 LiveContainer 私有接口。

## 兼容性与验证

| 目标 | 验证情况 |
| --- | --- |
| PvZ-Portable 0.3.2 | 五份真实存档通过二进制及 JSON 往返测试。测试者已确认游戏能读回修改，编辑器 0.3.0 的真机验收已完成。 |
| PvZ-Portable 0.3.3 | 已对比存档相关源码，尚未用该版本的独立样本和游戏进行加载验证。 |
| 旧版关卡 `.dat` | 暂不支持，不自动迁移。 |

编辑器 **0.3.1（构建 5）** 增加了应用内语言切换，并加强了并发写入时的恢复检查。请先用副本完成[本版真机复测](docs/compatibility.md)。

## 构建与测试

独立的 [SaveCore](SaveCore/Package.swift) 使用 Foundation 和 Swift Testing。Windows 开发环境需要 Swift 6 工具链、Windows SDK 和 Visual Studio C++ 构建工具。在项目根目录执行

```powershell
Set-Location SaveCore
swift build
swift test
Set-Location ..
```

当 `Samples/0.3.2/` 不存在时，真实样本测试会跳过。如需本地对照，请将有权使用的 `users.dat`、`user1.dat`、`game1_1.v4`、`game1_26.v4` 和 `game1_70.v4` 副本放入该目录。以下步骤仅用于可选的转换器对照，已有参考仓库和 PyYAML 时无需重复安装。

```powershell
git clone https://github.com/wszqkzqk/PvZ-Portable.git PvZ-Portable
git -C PvZ-Portable checkout --detach 513bb71ec33466e96515f7ab2aec7d6157b606c9
python -m pip install PyYAML
python Tools/compare.py
```

对照脚本会按[固定的上游版本](Tools/upstream.lock)核对转换器内容。请勿提交私人存档、JSON 导出文件、签名材料或备份。

本地 Windows 环境使用 Swift 6.4.4 时，默认的 Release 测试命令发现了 0 项测试。如需追加优化构建回归，请在 SaveCore 目录运行 `swift test -c release -Xswiftc -no-whole-module-optimization -Xlinker /OPT:NOREF`，并核对实际运行的测试数量。这些参数仅用于 Windows 测试。

[Windows 测试](.github/workflows/test.yml)在推送和拉取请求时运行。制作 iPhone 安装包时，在 GitHub Actions 手动运行 [Build unsigned iPhone IPA](.github/workflows/build-ios.yml)。macOS Runner 会选择 Xcode 26、核对 SDK、测试安全替换，再用 XcodeGen 根据 [project.yml](project.yml) 生成工程并编译 arm64 Release 版本。工作流检查语言资源后上传未签名的 IPA。下载构建产物并解压，用自己的安装工具（如 SideStore）签名。工作流不会公开发布应用。

## 技术来源与许可

- 编辑器采用 [GNU 通用公共许可证第 3 版](LICENSE)。SaveCore 使用 Swift 实现，Foundation 负责二进制数据处理，SwiftUI 提供界面，CryptoKit 用于对备份来源路径计算摘要。
- 存档布局、编号、棋盘规则和对照转换器参考 wszqkzqk 的 [PvZ-Portable](https://github.com/wszqkzqk/PvZ-Portable)。相关文件署名为 Copyright © 2026 Zhou Qiankang，采用 [LGPL-3.0-or-later](https://github.com/wszqkzqk/PvZ-Portable/blob/e8c1431375c41d269badfdbfa0aee2d4f97a77ec/LICENSE)。具体文件及提交见[上游研究记录](docs/upstream.md)。应用不包含游戏本体或转换器。
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) 用于生成工程，[PyYAML](https://github.com/yaml/pyyaml) 用于可选的对照测试，两者均未链接进应用。
- 本项目为独立工具。游戏名称和商标归各自权利人所有。

更多资料见[存档格式](docs/save-format.md)、[玩家字段](docs/user-save-fields.md)、[V4 字段](docs/v4-save-fields.md)、[游戏枚举](docs/game-enums.md)和[兼容性记录](docs/compatibility.md)。
