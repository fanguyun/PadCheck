<p align="center"><img src="Assets/JoyCheck.png" width="96" alt="PadCheck"></p>

# PadCheck

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-222222) ![Apple Silicon](https://img.shields.io/badge/DMG-arm64-007C91) ![Swift](https://img.shields.io/badge/Swift-SwiftUI-E54F26) [![MIT](https://img.shields.io/badge/License-MIT-22734A)](LICENSE)

**在 Mac 上检查手柄按键、摇杆回中和体感。** 无需账号，离线运行。支持把本次检测结果导出成 PNG，方便买二手手柄时核对，或维修前后对比。

[English](README_EN.md) · [使用指南与常见问题](docs/USER_GUIDE.md) · [更新记录](CHANGELOG.md) · [参与贡献](CONTRIBUTING.md)

![左右 Joy-Con 的按键检测，左手柄横握时同时显示方向键与 ABXY](docs/screenshots/joy-con-buttons.png)

## 下载与安装

1. 使用 **Apple 芯片 Mac、macOS 14 或更新版本**。在 GitHub 仓库的 **Releases → Assets** 中找 `JoyCheck-1.3.1-arm64.dmg`。如果没有 DMG，可按下方说明从源码构建。
2. 打开 DMG，将 `JoyCheck.app` 拖入「应用程序」。窗口显示 **PadCheck**；为兼容旧版，应用包、安装包和工程仍沿用 JoyCheck 文件名。
3. 在系统设置中配对蓝牙手柄，或用数据线连接支持 USB 的手柄。先退出占用手柄的游戏，再打开 PadCheck。

> 当前 DMG 使用本地临时签名，未经 Apple 公证。其他 Mac 可能阻止启动。请核实来源；若无法确认，请勿打开安装包，可检查源码后自行构建。

## 选择检测入口

| 手柄 | 从哪里开始 | 验证范围 |
| --- | --- | --- |
| 第一代 Joy-Con（左 / 右） | 「设备总览」→「开始引导体检」 | 实机确认左右连接、电量、校准信息、六轴读数和横竖握界面。震感需手动确认，NFC 需兼容标签。 |
| macOS 合并的 Joy-Con（L/R） | 「通用手柄」 | 实机确认系统可显示为一个手柄。要分别检查左右电量，请看专属页。 |
| Xbox、Switch Pro、八位堂、盖世小鸡等 | 「通用手柄」 | 需 macOS 识别为扩展手柄。通用输入已做模拟测试，未逐一实测这些型号。 |
| DualShock 4 / DualSense | 「通用手柄」 | 已实现触摸板坐标显示、DualSense 轻阻力测试，取决于系统提供的接口，待实机验证。 |
| Joy-Con 2 | 无专属适配 | 不在第一代 Joy-Con 的识别范围内。 |

![通用手柄页：macOS 将两个 Joy-Con 显示为一个逻辑手柄](docs/screenshots/general-gamepad.png)

## 第一次检测

1. **按键**：依次按下并松开每个键，别漏掉摇杆按压和滑轨上的 SL、SR。黄色代表正在按下，勾号代表本次收到过输入。左 Joy-Con 横握时可切换 ABXY 对照，不改变游戏映射。
2. **摇杆**：贴着外沿慢慢转圈，等方向覆盖达到 36/36。松开摇杆，点测回中并静置 3 秒。若偏移明显，换几个方向松手后复测。
3. **专项功能**：通用页可看扳机行程和死区预览；Joy-Con 专属页可看六轴曲线、体验四种震动，并在右手柄上试读 NFC 标签。
4. **保存**：在「通用手柄」或 Joy-Con「检测报告」中点「导出 PNG」。请在断开、重置或退出前保存，应用不维护历史记录。

检测进度不是通过率。设备标识和校准数据不能证明原装，未读到某项数据也不能单独判定硬件损坏。详见[指标解读与排障](docs/USER_GUIDE.md)。

## 从源码构建

安装 Xcode 15 或更高版本，在含有 `Package.swift` 的仓库根目录执行：

```sh
./script/build_and_run.sh --verify
```

这会构建并启动 `dist/JoyCheck.app`。生成当前 Mac 架构的 Release 应用、DMG 和源码 ZIP：

```sh
./script/build_and_run.sh --package
```

输出位于 `dist/`。需要完整文档和截图时，请使用仓库源码；脚本生成的精简源码包只随附中文 README。

## 隐私和许可

检测在本机完成。报告不包含蓝牙地址或 NFC 标签编号；分享前请检查设备信息、时间和检测结果。问题反馈请参阅[贡献指南](CONTRIBUTING.md)。

本项目采用 [MIT 许可证](LICENSE)。PadCheck 是独立工具，与任天堂、索尼、微软等厂商无隶属关系。
