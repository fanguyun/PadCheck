<p align="center"><img src="Assets/JoyCheck.png" width="96" alt="PadCheck"></p>

# PadCheck

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-222222) ![Apple Silicon](https://img.shields.io/badge/DMG-arm64-007C91) ![Swift](https://img.shields.io/badge/Swift-SwiftUI-E54F26) [![MIT](https://img.shields.io/badge/License-MIT-22734A)](LICENSE)

**Check buttons, stick drift and motion on your Mac.** PadCheck runs offline without an account. Save a PNG report to inspect a secondhand controller or compare readings before and after repairs.

[简体中文](README.md) · [User guide (Chinese)](docs/USER_GUIDE.md) · [Changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md)

![Joy-Con button view with the left controller held horizontally and ABXY labels beside the arrows](docs/screenshots/joy-con-buttons.png)

## Install

1. On an **Apple silicon Mac running macOS 14 or later**, look for `JoyCheck-1.3.1-arm64.dmg` under **Releases → Assets** on GitHub. If no disk image is available, build from source below.
2. Open the DMG and drag `JoyCheck.app` into Applications. The window and reports say **PadCheck**. The bundle filename, packages and Swift project retain the original JoyCheck name for upgrades.
3. Pair the controller in Bluetooth settings or use a data cable if the controller supports USB. Close games using the device, then launch PadCheck.

> The local build uses an ad hoc signature and is not notarized by Apple. Another Mac may block it. Only open packages from a source you trust, or review and build the source yourself.

## Choose a test

The app interface is in Chinese. Use these sidebar labels to get started:

| Controller | Where to start | What has been verified |
| --- | --- | --- |
| First-generation Joy-Con | 设备总览 → 开始引导体检 (guided check) | Both controllers connected on a Mac. Battery, calibration data, motion readings and grip views were visible. Vibration requires human confirmation; NFC needs a compatible tag. |
| Paired Joy-Con (L/R) | 通用手柄 (general gamepad) | macOS can expose the pair as one controller. Check the dedicated view for individual battery levels. |
| Xbox, Switch Pro, 8BitDo, GameSir and others | 通用手柄 | Requires an extended gamepad profile from macOS. General input was tested with simulated data, not each physical model. |
| DualShock 4 / DualSense | 通用手柄 | Touch coordinates and a DualSense resistance test are implemented where supported. Physical testing is pending. |
| Joy-Con 2 | No dedicated mode | Not matched by the first-generation device filter. |

![Two Joy-Con controllers presented as one gamepad by macOS](docs/screenshots/general-gamepad.png)

## Run a quick check

1. **Buttons:** Press and release each button, including stick clicks and rail buttons. Yellow means held; a checkmark means seen this session. In 手柄与按键, switch the left Joy-Con between 竖握 (upright) and 横握 (sideways). ABXY labels are visual hints only.
2. **Sticks:** Slowly trace the outer edge until 36/36 sectors are covered. Release the sticks, start the centering test and leave them untouched for three seconds. Repeat from different directions if the resting position looks off.
3. **Other inputs:** The general view shows trigger travel and a dead-zone preview. Input events per second are not hardware polling rate. The dedicated Joy-Con view provides motion traces, four rumble patterns and a right-side NFC check.
4. **Report:** Select 导出 PNG in the general view or under 检测报告. Export before resetting, disconnecting or quitting. There is no persistent history.

Progress tracks recorded items, not a pass rate. Device IDs and calibration data cannot prove authenticity. A missing reading alone does not establish hardware failure.

## Build from source

With Xcode 15 or later installed, run this from the directory containing `Package.swift` to build and launch `dist/JoyCheck.app`:

```sh
./script/build_and_run.sh --verify
```

To create a release build, DMG and source ZIP for the current Mac architecture in `dist/`:

```sh
./script/build_and_run.sh --package
```

Use the repository for the full documentation and screenshots. The packaging script includes only the Chinese README among the documentation files.

## Privacy and license

Testing happens locally. Reports omit Bluetooth addresses and NFC tag IDs. Check device details, timestamps and results before sharing. See [Contributing](CONTRIBUTING.md) to report compatibility issues.

[MIT License](LICENSE). PadCheck is independent and is not affiliated with Nintendo, Sony, Microsoft or other controller manufacturers.
