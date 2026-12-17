# 参与 PadCheck 开发

[中文首页](README.md) · [English README](README_EN.md) · [使用指南](docs/USER_GUIDE.md)

欢迎提交手柄兼容性实测、问题复现步骤、翻译和代码修复。即使不会写 Swift，一份能复现的设备记录也很有用。

## 反馈问题或新增兼容性记录

先检索已有 Issues，再复制下方模板。请区分「蓝牙已配对」「系统识别为手柄」和「具体功能已实测」。未尝试的项目请写“未测”，不要直接填“不支持”。

```text
PadCheck 版本 / 安装来源：
macOS 版本 / Mac 芯片：
手柄品牌、完整型号、固件版本（如已知）：
连接方式与手柄模式（蓝牙 / USB / 接收器）：
入口（通用手柄 / Joy-Con 专属）：
复现步骤：
预期结果 / 实际结果：
是否能重复出现：
已验证功能 / 未测项目：
```

请勿上传序列号、蓝牙地址、NFC 标签编号、完整系统日志或含个人路径的截图。需要附图时，只截取相关应用窗口并检查内容。

## 本地开发

使用 macOS 14 或更高版本及 Xcode 15 或更高版本。项目使用 Swift Package Manager，应用显示名为 PadCheck，源码目标和可执行文件名保留为 JoyCheck。可在 Xcode 中打开 `Package.swift`，也可在仓库根目录运行：

```sh
./script/build_and_run.sh --verify
```

脚本会重新启动项目目录内的调试应用。先保存需要保留的会话报告。命令成功只说明构建和进程检查通过，请再检查窗口和相关交互。

| 修改内容 | 主要文件（相对 `Sources/JoyCheck/`） |
| --- | --- |
| 页面、握法与按键绘图 | `App.swift`、`Visuals.swift`、`Overview.swift` |
| Joy-Con 接入、数据和协议 | `Hub.swift`、`Readings.swift`、`Protocol.swift` |
| 摇杆统计 | `Measurements.swift` |
| 通用手柄、布局与反馈 | `GamepadSession.swift`、`UniversalPanel.swift`、`GamepadDiagram.swift`、`PadFeedback.swift`、`GamepadEffects.swift` |
| PNG 报告 | `Report.swift`、`GamepadEffects.swift` |

## 提交前检查

- 一次 Pull Request 尽量只解决一个问题。说明改动原因、验证步骤、实际测试设备和未覆盖的场景。界面变化请附截图。
- 未连接时检查引导提示。连接后检查按键按下与松开、回中采样、重置、断开与重连。涉及多手柄时，确认一只设备的记录不会出现在另一只上。
- 涉及震动、阻力或 NFC 时，验证停止、切换页面和退出后的清理行为。避免写入手柄固件或校准区。
- 涉及报告时，检查导出图片内容、缺失数据和隐私；涉及文档时，保持中英文首页同步并验证相对链接。
- 不提交本机设置、个人检测记录、`.build/` 和 `dist/`。代码和文档贡献遵循 [MIT 许可证](LICENSE)。

## 维护者打包提示

仅在需要制作安装包时执行 `./script/build_and_run.sh --package`。脚本使用当前架构，输出同版本文件时会覆盖旧产物。对外发布前核对 `script/Info.plist`、[更新记录](CHANGELOG.md)、实际签名方式和下载文件名。

当前打包脚本只复制部分仓库文件。分享源码优先使用带版本标签的完整仓库归档，确保包含许可证、双语文档和图片。分发应用或源码时请附上 MIT 版权与许可声明。

## Reporting in English

Issues and pull requests in English are welcome. Include the app and macOS versions, Mac chip, controller model, connection mode, selected view, steps, expected and actual behavior, and what you tested on real hardware. Remove personal identifiers before sharing logs or screenshots. See the [English README](README_EN.md) for build commands.
