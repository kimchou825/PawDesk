# PawDesk — macOS 桌面宠物

<img src="assets/app_icon_1024.png" width="128" alt="PawDesk macOS 桌面宠物图标">

**PawDesk** 是一款用原生 Swift + AppKit 编写的轻量级 macOS 桌面宠物框架。以透明无边框悬浮窗运行，支持**热切换多皮肤**、**待机眨眼与鼠标眼神跟随**、**全局打字同步**、**多显示器跨屏跟随**、**ScreenCaptureKit 2D 像素级文字避让**，以及 **GitHub Releases 一键自动更新**。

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
| 单击桌宠 | 触发当前皮肤的随机专属动作（如有）与随机台词 |
| 拖动桌宠 | 自由移动到桌面任意位置（支持跨屏拖动） |
| 右击桌宠 / 点击菜单栏图标 | 打开完整控制菜单 |
| 皮肤专属动作（顶部） | 仅显示当前皮肤实际提供的专属动作，不同皮肤严格隔离 |
| 计时提醒 | 开启专注或喝水 / 久坐提醒，可设置时长、查看剩余时间或取消 |
| 自动溜达（点击切换） | 一键切换自动随机活动 / 原地待机 |
| 智能避让文字 | 开关屏幕像素检测与 2D 自动避让，默认开启 |
| 自动跨屏跟随 | 鼠标停在另一块显示器超过 4 秒时，沿公共拼接边走过去陪你 |
| 切换皮肤 | 热切换内置或自定义皮肤，支持打开自定义皮肤目录与重新扫描 |
| 调整大小 | 切换 92、116、160 三档尺寸，默认 116 |
| 检查更新 | 直连 GitHub Releases 检查最新版本并支持一键下载替换重启 |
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
- 专属动作（`action1*` / `action2*`，有素材才显示，无素材自动隐藏）
- 专属台词库（`greeting`、`quotes`、`escapeQuotes`、`crossScreenQuotes`）
- 眼神跟随坐标（`eyes`）

> **给其他 AI Agent 的皮肤制作 Skill**：完整规范、切图抠图与坐标校准指南见 [skills/create-pet-skin/SKILL.md](skills/create-pet-skin/SKILL.md)。

---

## 权限配置（按需开启）

不开启任何权限也可正常使用基础待机、走路、拖拽、眼神跟随和换皮肤。

### 1. 全局打字同步（输入监控 + 辅助功能）
在「系统设置 → 隐私与安全性」的 **输入监控** 和 **辅助功能** 中添加并启用 `PawDesk.app`，重启程序即可生效。代码仅监听按键触发事件以切换打字帧，**不读取或记录任何输入内容**。

### 2. 智能避让文字（屏幕录制）
在「系统设置 → 隐私与安全性 → 录屏与系统录音」中添加并启用 `PawDesk.app`，重启生效。
- 程序通过 `ScreenCaptureKit` 在本机内存中分析像素边缘密度（排除桌宠自身，不落盘、不上传）；
- 待机时每 1.5 秒及拖动松手后自动检查脚下是否压字，若压字则 2D 扫描周围寻找最近空白区并平滑走过去；
- 未授权或截屏失败时会自动熔断暂停检测，不会循环弹窗打扰。

---

## 项目结构

| 路径 | 用途 |
| --- | --- |
| `PawDesk.swift` | 窗口渲染、动画状态机、多皮肤加载、跨屏寻路、文字避让、自动更新 |
| `assets/skins/` | 内置皮肤包目录（默认含 `kunkun`） |
| `skills/create-pet-skin/SKILL.md` | 给 AI Agent 使用的皮肤包制作规范 Skill |
| `build.sh` | 编译、使用本机 `KunKunPet Dev` 证书签名并重启 App |
| `release.sh` | 自动升级版本号、编译签名、打包 zip 并发布到 GitHub Releases |
| `KunKunPet.app/` | 可直接运行的 macOS 应用包 |

---

## 编译与发版

安装 Xcode Command Line Tools 后，在项目目录中执行：

```bash
# 本地开发编译签名并重启（使用本机 KunKunPet Dev 证书，重编译不掉权限）
./build.sh

# 打包发布新版本（自动改版本号、编译签名、打 zip，装有 gh CLI 时自动发 Release）
./release.sh 1.2 "更新说明"
```

如果没有本机 `KunKunPet Dev` 证书，可用临时签名编译：

```bash
swiftc PawDesk.swift \
  -framework Cocoa -framework ApplicationServices -framework ScreenCaptureKit \
  -o PawDesk.app/Contents/MacOS/PawDesk
codesign --force --deep --sign - PawDesk.app
open PawDesk.app
```
