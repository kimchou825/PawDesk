# PawDesk — macOS 桌面宠物

<img src="assets/app_icon_1024.png" width="128" alt="PawDesk macOS 桌面宠物图标">

**PawDesk** 是一款用原生 Swift + AppKit 编写的轻量级 macOS 桌面宠物框架。以透明无边框悬浮窗运行（支持透明区域动态点击穿透），内置**热切换多皮肤**、**待机眨眼与鼠标眼神跟随**、**全局打字同步**、**情境彩蛋与稀有度抽卡**、**专注与喝水计时提醒**、**多显示器跨屏跟随**、**Apple Vision 中英文 OCR 智能文字避让**，以及 **GitHub Releases 一键自动更新**。

## 内置皮肤

| 皮肤 ID | 名称 | 状态栏图标 | 说明文档 |
| --- | --- | --- | --- |
| `kunkun` | 坤坤（经典小黑子） | 🏀 | [查看坤坤皮肤说明与台词列表](assets/skins/kunkun/README.md) |
| `dimple` | 小酒窝（灵能百分百） | 自定义小酒窝图标 | [查看小酒窝皮肤说明与动作彩蛋](assets/skins/dimple/README.md) |
| `yui` | 平泽唯（轻音少女） | 自定义呆唯图标 | [查看平泽唯皮肤说明与动作彩蛋](assets/skins/yui/README.md) |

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
| 系统状态联动 | 后台轻量监听电量与 CPU：电量低于 20% 且未接电源时播放「打哈欠/虚弱」并提醒充电；CPU 持续飙高时播放「满头大汗」并喊「电脑要起飞啦」（台式机无电池时低电量逻辑静默；可在 **`🎁 彩蛋动作`** 手动预览） |
| 拖动桌宠 | 自由移动到桌面任意位置（支持跨屏拖动） |
| 右击桌宠 | 打开精简控制菜单（计时提醒与常用开关） |
| 顶部状态栏图标 | 打开完整菜单，包含 **`🎁 彩蛋动作`** 二级目录（随时手动预览当前皮肤全部彩蛋，含低电量 / 高 CPU 动作） |
| 计时提醒 | 开启专注或喝水提醒，可设置时长与定期重复、查看剩余时间或取消 |
| 偏好设置 | 二级菜单统一管理：**自动溜达**（90% 溜达 / 10% 按稀有度触发彩蛋）、**智能避让文字**（Apple Vision OCR + 斜字识别，默认开）、**自动跨屏跟随**（双屏无缝镜像过渡）、**投屏共享隐身**（默认开，共享屏幕/录屏时自动对对方隐身）、**全屏时自动隐藏**（默认关，全屏应用上方常驻显示，开启后进全屏自动隐藏） |
| 今日战绩 | 查看今日敲击总数、最高手速（WPM）、最长连击、活跃/摸鱼时长与摸鱼率；连击超过 100 下时桌宠进入专属「狂暴打字 / 冒火」状态 |
| AI 助手监控 | 自动检测本机 **Codex** 与 **Antigravity** 安装与依赖状态，实时查看运行中会话、各模型额度余额与重置倒计时，支持一键安全接入 Antigravity 实时 Hook 与桌宠完工/低额度提醒（未安装对应工具时静默休眠，零开销） |
| 切换皮肤 | 热切换内置或自定义皮肤，支持打开自定义皮肤目录与重新扫描 |
| 调整大小 | 切换 92、116、160 三档尺寸，默认 116 |
| 检查更新 | 直连 GitHub Releases 查看富文本更新公告并支持一键下载替换重启 |
| 退出桌宠 | 退出程序 |

---

## 专注与喝水提醒

右击桌宠，在「计时提醒」中启动专注或喝水提醒。默认时长分别为 25 和 45 分钟。在「设置时长与循环…」中可分别选择 5 至 120 分钟（每 5 分钟一档），并可勾选 **定期重复**（到点后自动开启下一轮计时）。PawDesk 会记住所选时长与循环设置，两项可以同时运行，也可在同一菜单查看剩余时间或单独取消。

到点后，会在**当前鼠标所在屏幕**弹出全屏透明悬浮提醒演出（喝水为全屏涌动水波纹与漂浮气泡，专注为暖金光晕与星点粒子，中央分别播放当前皮肤的高清喝水 / 专注结束动画并配提示音），下方提供「喝好了 / 知道了」与「5 分钟后再提醒」按钮。退出 PawDesk 后计时结束。

## 系统状态联动（电量 / CPU）

后台在 utility 队列轻量采样本机电量与 CPU（可选参考热压力），不打断 60fps 主循环：

| 条件 | 桌宠反应 | 迟滞 / 冷却 |
| --- | --- | --- |
| 有内置电池、**未接电源**、电量 **&lt; 20%** | 播放皮肤 `tired`（打哈欠/虚弱），气泡提醒充电 | 电量 **≥ 25%** 或接上电源后退出；气泡冷却约 90 秒 |
| CPU 占用连续约 **7.5 秒 ≥ 75%**（或热压力 serious/critical） | 播放皮肤 `heat`（满头大汗），喊「电脑要起飞啦」 | CPU **&lt; 55%** 约 5 秒后退出；气泡冷却约 90 秒 |
| 台式机等无内置电池 | 低电量逻辑完全静默 | — |
| 自定义皮肤缺少 `tired` / `heat` 帧 | 不崩溃：保持/回到 idle，仍可弹气泡 | 可用 `skin.json` 的 `lowBatteryActionId` / `highCpuActionId` 指定动作 id |

内置三套皮肤均已提供 `tired_0..3` / `heat_0..3`，并出现在状态栏 **`🎁 彩蛋动作`** 里便于手动预览。

## AI 助手额度与运行会话监控（Codex & Antigravity）

菜单栏与右键菜单新增 **「⚡ AI 助手监控」**，面向所有 macOS 用户自动做环境与依赖检测，未安装对应工具时自动静默休眠（零后台开销、零弹窗打扰）：

- **Codex（免配置即用）**：检测到本机 Codex App、CLI 或 `~/.codex/` 目录后，自动增量解析最新会话日志中的 `rate_limits`（5h / 周额度、剩余百分比、重置倒计时与 Credits）以及实时运行中的会话阶段；绝不修改或覆盖用户现有的 `~/.codex/config.toml` 配置。
- **Antigravity（自动依赖体检 + 一键 Hook 接入）**：
  - **实时会话监控**：默认支持桌面端会话日志被动检测；同时在监控面板与菜单中提供 **「一键接入实时会话 Hook」**，安全合并写入 `~/.gemini/config/hooks.json`（仅注册 `SessionStart` / `PreInvocation` / `PostToolUse` / `PostInvocation` / `Stop`，不干涉 `PreToolUse` 工具权限弹窗，也不覆盖已有 Hook；支持一键卸载），零外部 Python/jq 依赖，桌面端 / IDE / `agy` CLI 全部通用。
  - **额度查询（`agy` CLI）**：自动检测 `~/.local/bin/agy`、Homebrew 及 `PATH` 中的 `agy` CLI 与登录状态，后台定时调用 `agy usage --json` 展示各模型组（Gemini / Claude & GPT 等）5 小时与周额度进度条及重置倒计时；若未安装或未登录，面板会清晰提示并提供一键复制安装/登录命令。
- **桌宠联动提醒（可随时开关）**：当 Codex 或 Antigravity 会话从运行转为完工时，或任一额度桶首次低于 15% 时，桌宠会自动冒泡提醒。

## 多皮肤扩展（Skin Pack）

本程序采用**严格隔离的皮肤包架构**——切换皮肤时会清空旧皮肤的动作帧、台词和状态栏图标，不会串台。

- **内置皮肤目录**：`assets/skins/<皮肤ID>/`
- **用户自定义皮肤目录**：`~/Library/Application Support/PawDesk/skins/<皮肤ID>/`

每个皮肤目录只需放一张 `idle_0.png`（256×256 透明底 PNG）和可选的 `skin.json`，即可定制：

- **身份与图标**：自定义显示名称、状态栏 Emoji 或彩色小图标
- **动画与表现**：行走、打字、拖拽抗议、自动打盹、悬浮呼吸，以及眼神跟随与眼眶裁切
- **专属彩蛋与稀有度**：配置扩展动作与随机抽卡权重，并绑定双击、四连点、摇晃、狂敲键盘、久坐关怀等情境触发
- **专属台词与分时段问候**：支持早 / 午 / 晚 / 深夜自动问候，以及日常、避让、跨屏、拖拽、睡醒等场景台词

> **给其他 AI Agent 的皮肤制作 Skill**：完整规范、切图抠图与坐标校准指南见 [skills/create-pet-skin/SKILL.md](skills/create-pet-skin/SKILL.md)。

---

## 权限配置（按需开启）

不开启任何权限也可正常使用基础待机、走路、拖拽、眼神跟随和换皮肤。

### 1. 全局打字同步（输入监控 + 辅助功能）
在「系统设置 → 隐私与安全性」的 **输入监控** 和 **辅助功能** 中添加并启用 `PawDesk.app`，重启程序即可生效。代码仅监听按键触发事件以切换打字帧，**不读取或记录任何输入内容**。

### 2. 智能避让文字（屏幕录制）
在「系统设置 → 隐私与安全性 → 录屏与系统录音」中添加并启用 `PawDesk.app`，重启生效。
- 程序通过 `ScreenCaptureKit` + **Apple Vision**（`VNRecognizeTextRequest`，中英文高精度 OCR，并带局部 `±45°` 旋转兜底识别图表斜向文字）在本机内存中识别真实文字区域（排除桌宠自身，忽略壁纸与纯图片，不落盘、不上传）；
- 待机时每 1.5 秒及拖动松手后自动检查脚下是否压字，若压字则 2D 扫描周围寻找最近空白区并平滑走过去；
- 开关状态会自动持久化；未授权或截屏失败时仅在本次运行暂停检测并保留设置，不会循环弹窗打扰。

---

## 项目结构

| 路径 | 用途 |
| --- | --- |
| `PawDesk.swift` | 窗口渲染、动画状态机、多皮肤加载、情境彩蛋、计时提醒、跨屏寻路、Vision OCR 文字避让、自动更新 |
| `assets/skins/` | 内置皮肤包目录（内置 `kunkun`、`dimple`、`yui` 三套皮肤及各自说明文档） |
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

如果没有本机 `KunKunPet Dev` 证书，可用临时签名编译（支持 macOS 13.0+，如需通用架构请直接运行 `./build.sh`）：

```bash
swiftc -O PawDesk.swift \
  -target arm64-apple-macos13.0 \
  -framework Cocoa -framework ApplicationServices -framework ScreenCaptureKit -framework Vision -framework IOKit \
  -o PawDesk.app/Contents/MacOS/PawDesk
codesign --force --deep --sign - PawDesk.app
open PawDesk.app
```
