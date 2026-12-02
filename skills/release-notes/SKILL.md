---
name: release-notes
description: Draft clean, scannable GitHub Release notes for PawDesk optimized for both GitHub Releases and PawDesk's in-app rich-text update popup. Use whenever preparing a new PawDesk release or rewriting release announcements.
---

# Writing PawDesk Release Notes

This skill defines the exact formatting, structure, and tone for **PawDesk** GitHub Release announcements. Because PawDesk fetches the GitHub Release page HTML and renders it directly inside its native macOS update popup (`420×240` rich-text card), keeping the Markdown structured and concise ensures the in-app announcement looks crisp and readable.

---

## 1. Required Structure

Follow this exact top-to-bottom layout:

1. **One-Sentence Opening Summary** (1 line, plain paragraph):
   - Summarize the headline highlight of this release in one short sentence.
   - **Do NOT** add `【更新公告】` or repeat the version title — the in-app popup already displays `发现 PawDesk 新版本 vX.Y` and `当前版本 → 最新版本`.
2. **Grouped Sections with `###` Headings** (2–3 sections max):
   - Use `###` headings with a single clean emoji, e.g.:
     - `### ✨ vX.Y 新增`
     - `### 🎁 彩蛋与体验优化`
     - `### 🐛 问题修复`
   - PawDesk renders `<h1>`–`<h6>` as `13.5pt` semibold headers with automatic spacing above and below.
3. **Scannable Bullet Points (`- **关键词**：说明`)** (3–5 bullets per section):
   - Start every bullet with a **short bold lead-in keyword** followed by a full-width colon (`**关键词**：`).
   - Keep each bullet concise (**1–2 sentences**, ideally ≤ 55 Chinese characters) so it reads cleanly with hanging indentation inside the `420px` popup card.
   - Wrap menu paths and UI labels in inline code backticks (e.g., `` `计时提醒 → 设置时长…` ``, `` `🎁 彩蛋动作` ``).

---

## 2. Strict Exclusions (DO NOT Include)

- **NO download / installation / system-requirement footer**:
  - Do **NOT** write lines like:
    - ~~`下载 PawDesk-v2.1.zip，解压后打开 PawDesk.app（适用 Apple Silicon Mac，macOS 26.0+）。`~~
  - In-app users already have the `立即一键更新` button, and GitHub Releases already displays the `.zip` asset right below the notes.
- **NO `【更新公告】` prefix** at the top of the body.
- **NO wall-of-text paragraphs**: Break multi-feature updates into short, parallel bullet points.
- **NO internal code jargon** (avoid Swift class names, file paths, commit hashes, or `UserDefaults` keys unless explicitly requested).

---

## 3. UI Terminology Consistency

Always match the actual menu labels in PawDesk:
- **右键菜单（桌宠本体）**：`计时提醒`、`偏好设置`（含 `自动溜达`、`智能避让文字`、`自动跨屏跟随`、`投屏共享隐身`）、`切换皮肤`、`调整大小`、`检查更新`、`退出桌宠`
- **顶部状态栏菜单**：`🎁 彩蛋动作`（用于手动预览当前皮肤的彩蛋动作）

---

## 4. Standard Template

```markdown
PawDesk X.Y 一句话总结本次核心更新。

### ✨ vX.Y 新增
- **功能名**：右键桌宠 → `菜单路径`，一句话说明怎么用与效果。
- **功能名**：补充关键默认行为或可选项。

### 🎁 体验优化
- **优化项**：简明说明用户能感知到的变化。
- **修复项**：简明说明解决了什么问题。
```

### Example (`v2.1`)

```markdown
PawDesk 2.1 支持分别自定义「专注」与「喝水 / 久坐」提醒时长。

### ✨ v2.1 新增
- **自定义时长**：右键桌宠 → `计时提醒 → 设置时长…`，专注与喝水/久坐均可在 **5～120 分钟**间选择（每 5 分钟一档，默认 25 / 45 分钟）。
- **记忆设置**：保存后菜单与气泡同步显示新时长，下次开启计时生效。
- **双计时独立运行**：可同时开启、查看剩余时间或单独取消；到点播放当前皮肤专属动作与台词（同时到期依次播放）。

### 🎁 彩蛋与体验优化
- **情境彩蛋**：支持双击、四连点、拖住摇晃、狂敲 30 键停手及专注 30 分钟关怀触发；内置皮肤随机活动 90% 溜达、10% 按稀有度抽彩蛋。
- **菜单精简**：右键专注常用开关与计时，手动预览彩蛋移至顶部状态栏 `🎁 彩蛋动作`。
- **小酒窝台词**：按早/午/晚/深夜自动切换问候，精修全套人设台词。
- **文字避让**：默认开启并记住开关状态，录屏异常时自动暂停且不覆盖设置。
```
