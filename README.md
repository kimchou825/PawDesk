# PawDesk — macOS 桌面宠物

<img src="assets/app_icon_1024.png" width="128" alt="PawDesk macOS 桌面宠物图标">

**PawDesk** 是一款用原生 Swift + AppKit 编写的轻量级 macOS 桌面宠物框架。以透明无边框悬浮窗运行（支持透明区域动态点击穿透），内置**热切换多皮肤**、**待机眨眼与鼠标眼神跟随**、**全局打字同步**、**情境彩蛋与稀有度抽卡**、**专注与喝水计时提醒**、**多显示器跨屏跟随**、**Apple Vision 中英文 OCR 智能文字避让**，以及 **GitHub Releases 一键自动更新**。

## 内置皮肤

| 皮肤 ID | 名称 | 状态栏图标 | 说明文档 |
| --- | --- | --- | --- |
| `kunkun` | 坤坤（经典小黑子） | 🏀 | [查看坤坤皮肤说明与台词列表](assets/skins/kunkun/README.md) |
| `dimple` | 小酒窝（灵能百分百） | 自定义小酒窝图标 | [查看小酒窝皮肤说明与动作彩蛋](assets/skins/dimple/README.md) |

> 欢迎通过皮肤包扩展任意新角色（小猫、小狗、二次元角色等），无需修改代码或重新编译。

---

## 启动与操作

当前内置 App 适用于 Apple Silicon Mac。

从 [GitHub Releases](https://github.com/kimchou825/PawDesk/releases/latest) 下载压缩包解压后打开 `PawDesk.app`，或克隆仓库运行：

```bash
git clone https://github.com/kimchou825/PawDesk.git
cd PawDesk
open PawDesk.app
```

程序启动后以菜单栏后台应用运行（不占 Dock 图标），状态栏图标由当前皮肤自动决定（默认 `🐾`）。

| 操作 | 效果 |
| --- | --- |
| 单击桌宠 | 按皮肤稀有度权重触发随机彩蛋动作与台词（透明留白与气泡区自动点透底层窗口） |
| 情境彩蛋互动 | 双击、2.4 秒内四连点、拖住猛摇、8 秒内狂敲 30 键停手、连续专注 30 分钟均可触发各皮肤专属彩蛋（详见各皮肤说明） |
| 拖动桌宠 | 自由移动到桌面任意位置（支持跨屏拖动） |
| 右击桌宠 | 打开精简控制菜单（计时提醒与常用开关） |
| 顶部状态栏图标 | 打开完整菜单，包含 **`🎁 彩蛋动作`** 二级目录（随时手动预览当前皮肤全部彩蛋） |
| 计时提醒 | 开启专注或喝水 / 久坐提醒，可设置时长、查看剩余时间或取消 |
| 自动溜达（点击切换） | 一键切换自动随机活动（90% 溜达 / 10% 按稀有度触发彩蛋）或原地待机 |
| 智能避让文字 | 开关 Apple Vision OCR 文字检测与 2D 自动避让，默认开启并记住开关状态 |
| 自动跨屏跟随 | 鼠标停在另一块显示器超过 4 秒时，沿公共拼接边走过去陪你 |
| 切换皮肤 | 热切换内置或自定义皮肤，支持打开自定义皮肤目录与重新扫描 |
| 调整大小 | 切换 92、116、160 三档尺寸，默认 116 |
| 检查更新 | 直连 GitHub Releases 查看富文本更新公告并支持一键下载替换重启 |
| 退出桌宠 | 退出程序 |

---

## 专注与喝水提醒

右击桌宠，在「计时提醒」中启动专注或喝水 / 久坐提醒。默认时长分别为 25 和 45 分钟。在「设置时长」中可分别选择 5 至 120 分钟，每 5 分钟一档。PawDesk 会记住所选时长，并在下次启动计时时使用。两项可以同时运行，也可在同一菜单查看剩余时间或单独取消。

到点后，当前皮肤会挥手并显示台词。每次开启只提醒一次，退出 PawDesk 后计时结束。

## 多皮肤扩展（Skin Pack）

本程序采用**严格隔离的皮肤包架构**——切换皮肤时会清空旧皮肤的动作帧、台词和状态栏图标，不会串台。

- **内置皮肤目录**：`assets/skins/<皮肤ID>/`
- **用户自定义皮肤目录**：`~/Library/Application Support/PawDesk/skins/<皮肤ID>/`

每个皮肤目录至少包含 `idle_0.png`（256×256 透明底 PNG）和可选的 `skin.json`，即可自定义：
- 皮肤显示名（`name`）与状态栏图标（`menuBarIcon` Emoji 或 `menuBarIconImage` PNG）
- 专属动作与扩展彩蛋（`action1*` / `action2*`、`extraActions`，支持自定义稀有度权重 `randomWeight`）
- 情境彩蛋触发绑定（`greetingActionId`、`doubleClickActionId`、`rapidClickActionId`、`shakeActionId`、`typingBurstActionId`、`careActionId`、`escapeDoneActionId`）
- 拖拽/打盹动画与灵体悬浮待机（`dragPrefix`、`sleepPrefix`、`autoSleepSeconds`、`floatIdle`）
- 专属台词库与分时段问候（`timeGreetings` 早/午/晚/深夜自动切换、`greeting`、`quotes`、`escapeQuotes`、`crossScreenQuotes`、`dragQuotes`、`sleepQuote`、`wakeQuote`）
- 眼神跟随坐标与眼眶裁切区（`eyes`、`leftClip` / `rightClip`）

> **给其他 AI Agent 的皮肤制作 Skill**：完整规范、切图抠图与坐标校准指南见 [skills/create-pet-skin/SKILL.md](skills/create-pet-skin/SKILL.md)。

---

## 权限配置（按需开启）

不开启任何权限也可正常使用基础待机、走路、拖拽、眼神跟随和换皮肤。

### 1. 全局打字同步（输入监控 + 辅助功能）
在「系统设置 → 隐私与安全性」的 **输入监控** 和 **辅助功能** 中添加并启用 `PawDesk.app`，重启程序即可生效。代码仅监听按键触发事件以切换打字帧，**不读取或记录任何输入内容**。

### 2. 智能避让文字（屏幕录制）
在「系统设置 → 隐私与安全性 → 录屏与系统录音」中添加并启用 `PawDesk.app`，重启生效。
- 程序通过 `ScreenCaptureKit` + **Apple Vision（`VNRecognizeTextRequest`，中英文高精度 OCR）**在本机内存中识别真实文字区域（排除桌宠自身，忽略壁纸与纯图片，不落盘、不上传）；
- 待机时每 1.5 秒及拖动松手后自动检查脚下是否压字，若压字则 2D 扫描周围寻找最近空白区并平滑走过去；
- 开关状态会自动持久化；未授权或截屏失败时仅在本次运行暂停检测并保留设置，不会循环弹窗打扰。

---

## 项目结构

| 路径 | 用途 |
| --- | --- |
| `PawDesk.swift` | 窗口渲染、动画状态机、多皮肤加载、情境彩蛋、计时提醒、跨屏寻路、Vision OCR 文字避让、自动更新 |
| `assets/skins/` | 内置皮肤包目录（内置 `kunkun`、`dimple` 两套皮肤及各自说明文档） |
| `skills/create-pet-skin/SKILL.md` | 给 AI Agent 使用的皮肤包制作与台词审查规范 Skill |
| `skills/release-notes/SKILL.md` | 给 AI Agent 使用的 GitHub Release 更新公告编写规范 Skill |
| `build.sh` | 编译、使用本机 `KunKunPet Dev` 证书签名并重启 App |
| `release.sh` | 自动升级版本号、编译签名、打包 zip 并发布到 GitHub Releases |
| `PawDesk.app/` | 可直接运行的 macOS 应用包 |

---

## 编译与发版

安装 Xcode Command Line Tools 后，在项目目录中执行：

```bash
# 本地开发编译签名并重启（使用本机 KunKunPet Dev 证书，重编译不掉权限）
./build.sh

# 打包发布新版本（自动改版本号、编译签名、打 zip，装有 gh CLI 时自动发 Release）
./release.sh 2.2 "更新说明"
```

如果没有本机 `KunKunPet Dev` 证书，可用临时签名编译：

```bash
swiftc PawDesk.swift \
  -framework Cocoa -framework ApplicationServices -framework ScreenCaptureKit -framework Vision \
  -o PawDesk.app/Contents/MacOS/PawDesk
codesign --force --deep --sign - PawDesk.app
open PawDesk.app
```
