# KunKunPet 坤坤桌宠

用 Swift 和 AppKit 编写的 macOS 桌宠。角色以透明悬浮窗口显示，支持待机眨眼、眼神跟随、走路、打篮球、唱跳和随键盘输入打字。

## 启动与操作

双击 `KunKunPet.app`，或在终端执行：

```bash
cd /Users/bytedance/.gemini/antigravity/scratch/kunkun-pet
open KunKunPet.app
```

当前内置可执行文件适用于 Apple Silicon Mac。程序启动后出现在屏幕底部，菜单栏显示篮球图标，不显示 Dock 图标。

| 操作 | 效果 |
| --- | --- |
| 单击桌宠 | 随机打篮球或唱跳，并显示台词气泡 |
| 拖动桌宠 | 移动位置，拖动期间播放唱跳动作 |
| 右击桌宠或点击菜单栏篮球图标 | 打开动作、大小、位置和退出菜单 |
| 选择“桌面溜达” | 开启自动活动，穿插走路、篮球、唱跳和待机 |
| 选择“原地待机” | 停止自动活动，保留点击和打字互动 |
| 选择“模拟打字演示” | 连续播放打字动作，便于检查素材 |
| 选择“调整大小” | 切换 92、116、160 三档尺寸，默认 116 |
| 选择“回到屏幕底部中央” | 将桌宠移回主屏幕底部 |
| 选择“退出坤坤桌宠” | 退出程序 |

每次按键会交替切换左右手打字帧，停止输入约 0.7 秒后回到待机。待机时约每 4.5 秒眨眼一次。

## 开启键盘互动

首次启动会请求输入监控和辅助功能权限。在“系统设置 → 隐私与安全”的对应列表中启用 KunKunPet，然后退出并重新打开程序。

全局按键通过 `CGEventTap` 监听，创建失败时尝试 `NSEvent` 全局监听。按键事件触发打字动作，代码不读取按键文本。没有全局监听权限时，可用“模拟打字演示”检查动作。

## 项目文件

| 路径 | 用途 |
| --- | --- |
| `KunKunPet.swift` | 窗口、绘制、动作切换、输入监听和菜单逻辑 |
| `assets/` | 编辑和保存单帧 PNG 素材 |
| `sprite-sheet-16-white.png` | 16 格白底动作合图，供切帧使用 |
| `KunKunPet.app/Contents/MacOS/KunKunPet` | App 实际运行的可执行文件 |
| `KunKunPet.app/Contents/Resources/assets/` | App 优先读取的素材目录 |
| `KunKunPet.app/Contents/Info.plist` | App 名称、标识和后台菜单栏应用配置 |

素材在启动时一次性加载。程序依次查找 App 资源目录下的 `assets`、App 同级的 `assets`、本机项目绝对路径下的 `assets`，使用第一个含有 `idle_0.png` 的目录；其余帧也从这个目录读取。

## 准备动作素材

使用 256×256 的透明底 PNG。保持各帧角色大小、居中位置和脚底高度一致，篮球、键盘和头发都应完整落在画布内。白底合图需要先切帧并去除背景，程序不会自动抠图。

| 动作 | 文件名 | 数量 |
| --- | --- | --- |
| 待机 | `idle_0.png` 睁眼，`idle_1.png` 眨眼 | 2 |
| 打字 | `type_0.png`、`type_1.png`，左右手交替按键 | 2 |
| 走路 | `walk_0.png` 至 `walk_3.png`，默认朝右 | 4 |
| 篮球 | `bball_0.png` 至 `bball_3.png` | 4 |
| 唱跳 | `dance_0.png` 至 `dance_3.png` | 4 |
| 眼神跟随底图 | `idle_0_eyes.png`，供程序叠加可移动瞳孔 | 1 |

16 格合图按以下顺序切分：

```text
第 1 行：idle_0   idle_1   type_0   type_1
第 2 行：walk_0   walk_1   walk_2   walk_3
第 3 行：bball_0  bball_1  bball_2  bball_3
第 4 行：dance_0  dance_1  dance_2  dance_3
```

`idle_0_eyes.png` 需要另行准备，保留眼白并去掉原瞳孔，程序在其上绘制随鼠标移动的瞳孔。缺少这张图时，待机使用 `idle_0.png`。缺少全部打字帧时，程序在待机图上绘制键盘和交替敲击的爪子。

目录中的 `idle.png`、`dance.png` 和 `basketball.png` 不参与当前动作加载。

## 替换素材并重启

1. 通过桌宠菜单退出程序。
2. 将新素材以对应文件名放入项目的 `assets/`。
3. 同步到 App 内置目录，重新进行本机签名并启动：

```bash
cd /Users/bytedance/.gemini/antigravity/scratch/kunkun-pet
cp assets/*.png KunKunPet.app/Contents/Resources/assets/
codesign --force --sign - KunKunPet.app
open KunKunPet.app
```

只修改图片时，无需重新编译 Swift。重新签名用于更新 App 中已变更的资源记录。

## 编译代码

安装 Xcode Command Line Tools 后，在现有项目目录中编译。先通过桌宠菜单退出正在运行的程序。

```bash
cd /Users/bytedance/.gemini/antigravity/scratch/kunkun-pet
xcrun swiftc -O KunKunPet.swift \
	-framework Cocoa \
	-framework ApplicationServices \
	-o KunKunPet.app/Contents/MacOS/KunKunPet
cp assets/*.png KunKunPet.app/Contents/Resources/assets/
codesign --force --sign - KunKunPet.app
open KunKunPet.app
```

编译使用本机默认架构。修改 `KunKunPet.swift` 后，需重新编译才能在 App 中生效。

## 已知限制

- 眼神跟随的眼睛位置按当前 256×256 待机图写在 `drawTrackedPupils` 中。更换脸部位置后，需要同步调整坐标并重新编译。
- 自动行走边界和位置重置使用主屏幕的可用区域，未实现跨屏行走。
- 菜单栏菜单在键盘监听初始化前创建，权限状态文字可能过时。右击桌宠会重新生成菜单；实际监听效果可通过在其他应用中打字确认。
