# KunKunPet 坤坤桌宠

<img src="assets/idle_0.png" width="220" alt="穿灰色背带裤、抱篮球的坤坤桌宠">

用 Swift 和 AppKit 编写的 macOS 桌宠。角色以透明悬浮窗口显示，支持待机眨眼、眼神跟随、走路、打篮球、唱跳、随键盘输入打字，以及避让文字密集区域。角色统一穿黑色上衣、白色背带、灰色背带裤和黑鞋。

## 启动与操作

当前内置 App 适用于 Apple Silicon Mac，最低系统版本为 macOS 26.0。

从 [GitHub Releases](https://github.com/kimchou825/kunkun-pet/releases/latest) 下载 App 压缩包，解压后打开 `KunKunPet.app`。也可以克隆仓库后启动：

```bash
git clone https://github.com/kimchou825/kunkun-pet.git
cd kunkun-pet
open KunKunPet.app
```

程序启动后出现在屏幕底部，菜单栏显示篮球图标，不显示 Dock 图标。

| 操作 | 效果 |
| --- | --- |
| 单击桌宠 | 随机打篮球或唱跳，并显示台词气泡 |
| 拖动桌宠 | 移动位置，拖动期间播放唱跳动作 |
| 右击桌宠或点击菜单栏篮球图标 | 打开动作、大小、位置和退出菜单 |
| 选择“桌面溜达” | 开启自动活动，穿插走路、篮球、唱跳和待机 |
| 选择“原地待机” | 停止随机活动，保留点击、打字互动和文字避让 |
| 选择“智能避让文字” | 开关遮挡检测与自动避让，默认开启 |
| 选择“调整大小” | 切换 92、116、160 三档尺寸，默认 116 |
| 选择“回到屏幕底部中央” | 将桌宠移回主屏幕底部 |
| 选择“自动跨屏跟随” | 控制鼠标停在另一块屏幕时是否自动跟过去 |
| 选择“召唤到当前鼠标屏幕” | 将桌宠移到鼠标所在屏幕底部 |
| 选择“检查更新” | 查看 GitHub 上的最新版本 |
| 选择“退出坤坤桌宠” | 退出程序 |

每次按键会交替切换左右手打字帧，停止输入约 0.7 秒后回到待机。待机时约每 4.5 秒眨眼一次。

启动后会自动检查 GitHub Release。发现新版时，发布页提供 App 压缩包即可在提示中选择一键更新。

## 触发台词列表

| 触发场景 | 触发概率 | 可能出现的台词 |
| --- | --- | --- |
| 启动问候 | 100% | `全民制作人们大家好 🏀` |
| 单击桌宠 | 100%（随机） | `鸡你太美~`、`练习时长两年半`、`你干嘛~哎哟`、`唱、跳、rap、篮球`、`小黑子露出鸡脚了吧`、`只因你太美 🏀`、`全民制作人们大家好`、`你让我拿什么荔枝`、`食不食油饼`、`香精煎鱼食不食`、`再黑发律师函了`、`黄昏见证真正的信徒`、`黑了整整两坤年`、`记得带上你的篮球`、`中分头背带裤` |
| 随机自主打篮球 / 唱跳 | 50% | 同上随机台词 |
| 菜单选择「打篮球」 / 「铁山靠」 | 100% | `唱、跳、rap、篮球 🏀` / `鸡你太美~ 🐥` |
| 自动避让文字 | 35% | `你干嘛~哎哟`、`小黑子别推我`、`只因你太美 🏀`、`练习时长两年半`、`食不食油饼`、`你让我拿什么荔枝`、`爱鲲不惹事 🐥`、`律师函警告` |
| 自动跨屏跟随 / 手动召唤跨屏 | 35% / 50% | `小黑子别跑 🏀`、`你干嘛~哎哟`、`哪里有ikun哪里就有我`、`跨屏铁山靠 🐥`、`两坤年的羁绊`、`黄昏见证真正的信徒`、`露出鸡脚了吧`、`开庭带上你的篮球` |

## 开启键盘互动

在“系统设置 → 隐私与安全”的“输入监控”和“辅助功能”列表中添加并启用 KunKunPet，然后退出并重新打开程序。菜单中的键盘权限项可打开“输入监控”设置。

全局按键通过 `CGEventTap` 监听，创建失败时尝试 `NSEvent` 全局监听。按键事件触发打字动作，代码不读取按键文本。

## 开启文字避让

在“系统设置 → 隐私与安全”中，为 KunKunPet 开启屏幕录制权限，然后重启程序。也可以先关闭再开启菜单中的“智能避让文字”，触发权限请求。

程序通过 ScreenCaptureKit 截取屏幕画面，排除桌宠自身，再比较相邻像素的亮度差，寻找线条和文字密集区域。截图在本机内存中分析。

- 待机时约每 1.5 秒检查脚下区域，拖动结束后也会检查。如果遮挡区域较密集，就在周围 700 点范围内寻找较空的位置并走过去。
- 普通行走时约每 0.35 秒检查前方。前方密集而后方较空时掉头，两侧都密集时停下。
- 避让目标的竖直距离大于水平距离时，向上播放背面迈步帧，向下播放正面迈步帧；以水平移动为主时播放左右走路帧。抵达目标后恢复待机。
- 避让时有 35% 的概率显示随机台词。

没有屏幕录制权限时，避让检测跳过，其他互动继续运行。若希望桌宠完全留在原地，同时选择“原地待机”并关闭“智能避让文字”。

## 项目文件

| 路径 | 用途 |
| --- | --- |
| `KunKunPet.swift` | 窗口、绘制、动作切换、输入监听和菜单逻辑 |
| `build.sh` | 编译、使用本机开发证书签名并重启 App |
| `assets/` | 编辑和保存单帧 PNG 素材 |
| `sprite-sheet-24.png` | 24 格透明底动作合图，供切帧使用 |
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
| 走路 | `walk_0.png` 至 `walk_3.png`，原图朝左，程序按移动方向镜像 | 4 |
| 篮球 | `bball_0.png` 至 `bball_3.png` | 4 |
| 唱跳 | `dance_0.png` 至 `dance_3.png` | 4 |
| 向上移动 | `move_up_0.png` 至 `move_up_3.png`，背面向上迈步 | 4 |
| 向下移动 | `move_down_0.png` 至 `move_down_3.png`，正面向下迈步 | 4 |
| 眼神跟随底图 | `idle_0_eyes.png`，供程序叠加可移动瞳孔 | 1 |

24 格合图按以下顺序切分：

```text
第 1 行：idle_0   idle_1   type_0   type_1
第 2 行：walk_0   walk_1   walk_2   walk_3
第 3 行：bball_0  bball_1  bball_2  bball_3
第 4 行：dance_0  dance_1  dance_2  dance_3
第 5 行：move_up_0    move_up_1    move_up_2    move_up_3
第 6 行：move_down_0  move_down_1  move_down_2  move_down_3
```

`idle_0_eyes.png` 需要另行准备，保留眼白并去掉原瞳孔，程序在其上绘制随鼠标移动的瞳孔。缺少这张图时，待机使用 `idle_0.png`。缺少全部打字帧时，程序在待机图上绘制键盘和交替敲击的爪子。

目录中的 `idle.png`、`dance.png` 和 `basketball.png` 不参与当前动作加载。

## 替换素材并重启

1. 通过桌宠菜单退出程序。
2. 将新素材以对应文件名放入项目的 `assets/`。
3. 同步到 App 内置目录，重新进行本机签名并启动：

```bash
cd kunkun-pet
cp assets/*.png KunKunPet.app/Contents/Resources/assets/
codesign --force --sign - KunKunPet.app
open KunKunPet.app
```

只修改图片时，无需重新编译 Swift。重新签名用于更新 App 中已变更的资源记录。

## 编译代码

安装 Xcode Command Line Tools 后，在项目目录中编译。`build.sh` 使用名为 `KunKunPet Dev` 的本机代码签名证书，编译后退出并重新启动桌宠。脚本不复制外层素材，替换图片时先同步：

```bash
cd kunkun-pet
cp assets/*.png KunKunPet.app/Contents/Resources/assets/
./build.sh
```

没有该证书时，可用以下命令编译并做临时签名。先通过桌宠菜单退出正在运行的程序。

```bash
cd kunkun-pet
xcrun swiftc -O KunKunPet.swift \
	-framework Cocoa \
	-framework ApplicationServices \
	-framework ScreenCaptureKit \
	-o KunKunPet.app/Contents/MacOS/KunKunPet
cp assets/*.png KunKunPet.app/Contents/Resources/assets/
codesign --force --sign - KunKunPet.app
open KunKunPet.app
```

编译使用本机默认架构。修改 `KunKunPet.swift` 后，需重新编译才能在 App 中生效。临时签名或更换签名身份后，可能需要在系统设置中重新添加 App 并授权。

键盘监听启动状态和截图失败信息写入 `/tmp/kunkun_key.log`。

## 已知限制

- 眼神跟随的眼睛位置按当前 256×256 待机图写在 `drawTrackedPupils` 中。更换脸部位置后，需要同步调整坐标并重新编译。
- 避让依据像素边缘密度，不识别文字内容；图片和复杂背景也可能触发避让，候选位置不保证完全空白。
- 普通行走和前方检测使用桌宠所在屏幕，位置重置使用主屏幕。
- `build.sh` 依赖本机的 `KunKunPet Dev` 证书，证书不随仓库提供。
- 菜单栏菜单在键盘监听初始化前创建，权限状态文字可能过时。右击桌宠会重新生成菜单；实际监听效果可通过在其他应用中打字确认。
