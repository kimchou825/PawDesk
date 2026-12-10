---
name: create-pet-skin
description: Create, package, and install custom desktop pet skin packs (sprites, skin.json, custom actions, quotes, menu bar icon, and eye-tracking coordinates) for this macOS desktop pet app. Use whenever the user asks to design, generate, convert, or install a new pet character/skin.
---

# Creating a Desktop Pet Skin Pack

This skill defines the exact contract for creating a drop-in **Skin Pack** for the macOS Desktop Pet app (`PawDesk.app`). Skins are hot-loaded at runtime without recompiling Swift code, and all actions, quotes, eye coordinates, and menu bar icons are strictly isolated per skin.

---

## 1. Where to Install a Skin

Each skin lives in its own folder named `<skin-id>` (lowercase alphanumeric, `-`, `_`, e.g., `cat`, `shiba`, `pikachu`):

- **User custom skins directory (recommended for runtime installation without touching the app bundle):**
  `~/Library/Application Support/PawDesk/skins/<skin-id>/`
- **Bundled skins directory (when contributing a built-in skin to this repo):**
  `assets/skins/<skin-id>/` (and synced to `PawDesk.app/Contents/Resources/assets/skins/<skin-id>/`)

A folder is automatically recognized as a valid skin if it contains **`idle_0.png`**.

---

## 2. Sprite Frame Contract

All sprite frames must be **256×256 transparent-background RGBA PNGs**, bottom-center aligned with consistent character scale and foot baseline across frames (leave ~6–10px bottom margin).

| Category | Required? | Filenames | Notes |
| --- | --- | --- | --- |
| **Idle** | **Required** (`idle_0.png`) | `idle_0.png` (eyes open), `idle_1.png` (blinking, optional) | Displayed when resting. Blinks every ~4.5s if `idle_1.png` exists. |
| **Eye Tracking Base** | Optional | `idle_0_eyes.png` | Copy of `idle_0.png` with static black pupils cleanly erased (leaving warm/white eyeballs). If omitted, eye tracking is automatically disabled for this skin. |
| **Walk (Horizontal)** | Optional | `walk_0.png` .. `walk_3.png` | **Artwork should face LEFT** (the renderer mirrors it horizontally when walking right). If omitted, skin stays stationary unless dragged. |
| **Walk (Up / Down)** | Optional | `move_up_0.png` .. `move_up_3.png`, `move_down_0.png` .. `move_down_3.png` | Used during 2D vertical movement (text avoidance & cross-screen). Falls back to `idle_0.png` if omitted. |
| **Typing Sync** | Optional | `type_0.png`, `type_1.png` | Alternated 1:1 on global keystrokes (e.g., left paw / right paw tapping a mini keyboard). If omitted, the app renders a built-in mini keyboard overlay on top of idle. |
| **Rage Typing (100+ Combo)** | Optional | `rage_type_0.png` .. `rage_type_3.png` (or custom `rageTypePrefix`) | Triggered automatically when the user hits a 100+ keystroke combo (≤ 2.5s between keys), paired with a live `🔥 100+` combo badge and energetic micro-shake. |
| **Special Action 1** | Optional | `<action1Prefix>_0.png` .. `_3.png` (default `bball_0..3.png` or `action1_0..3.png`) | **Skin-specific!** Only shown in the top status bar's `🎁 彩蛋动作` submenu and weighted random triggers if these PNGs exist in this skin's folder. |
| **Special Action 2** | Optional | `<action2Prefix>_0.png` .. `_3.png` (default `dance_0..3.png` or `action2_0..3.png`) | **Skin-specific!** Only shown in the top status bar's `🎁 彩蛋动作` submenu, weighted random triggers, and drag fallback if these PNGs exist in this skin's folder. |
| **Menu Bar Icon** | Optional | Any PNG referenced by `menuBarIconImage` (e.g. `menubar_icon.png`) | Recommended 36×36 RGBA PNG (displayed at 18×18 pt in the macOS menu bar). |
| **Full-Screen Reminder Animations** | Optional | `remind_break_0..3.png` (water reminder) & `remind_focus_0..3.png` (focus celebration) | **Recommended 512×512 RGBA PNGs** (rendered large at ~340×340 pt on Retina full-screen reminder overlays). Slice from a `1536×1024` 2×2 sheet using a **shared scale factor** across all 4 frames so jump/lean-in enlargement is preserved. |

> **Strict Skin Isolation**: Never assume frames or quotes from another skin (such as `kunkun`) will be inherited. If a skin does not include Action 1, Action 2, or quotes, those menu items / animations / bubbles are automatically omitted.

---

## 3. `skin.json` Schema

Place an optional `skin.json` inside `<skin-id>/skin.json`. Every field is optional:

```json
{
  "name": "橘猫（摸鱼版）",
  "menuBarIcon": "🐱",
  "menuBarIconImage": "menubar_icon.png",
  "greeting": "喵~ 今天也要好好摸鱼",
  "action1Title": "🧶 玩毛线球",
  "action1Prefix": "yarn",
  "action1Quote": "抓到了！🧶",
  "action2Title": "💤 伸懒腰打盹",
  "action2Prefix": "sleep",
  "action2Quote": "困了困了... 💤",
  "quotes": [
    "喵呜~",
    "摸摸头",
    "该喝水啦",
    "别卷了歇会儿"
  ],
  "escapeQuotes": [
    "挡着你看字啦，溜了~",
    "喵！别挤我"
  ],
  "crossScreenQuotes": [
    "我来这块屏巡逻啦 🐾",
    "去哪都跟着你"
  ],
  "eyes": {
    "left": [109.0, 93.0, 5.0, 6.5],
    "right": [142.0, 93.0, 5.0, 6.5],
    "pupilSize": [12.0, 12.5]
  }
}
```

### Field Reference
- `name`: Display name shown in the `🎨 切换皮肤` submenu. Defaults to folder name.
- `menuBarIcon`: Emoji or short text shown in the macOS top menu bar (default `"🐾"`).
- `menuBarIconImage`: Optional PNG filename inside the skin folder. Takes precedence over `menuBarIcon` when present and valid.
- `greeting`: Fallback speech bubble shown on startup or immediately after switching to this skin. Leave empty `""` or omit for no greeting bubble.
- `timeGreetings` *(optional, recommended)*: Time-of-day greeting object `{ "morning": "...", "afternoon": "...", "evening": "...", "night": "..." }` (`05–11`, `12–17`, `18–22`, `23–04`). Overrides `greeting` when matched so morning/night greetings never feel out of place.
- `reminders` *(optional, recommended)*: Full-screen water & focus reminder configuration `{ "prefix": "remind_break", "focusPrefix": "remind_focus", "waterQuote": "...", "focusQuote": "..." }`. `prefix` loads 4 water-reminder frames (`remind_break_0..3.png`), and optional `focusPrefix` loads 4 dedicated focus-celebration frames (`remind_focus_0..3.png`, falling back to `prefix` if omitted). Both should be high-res `512×512` transparent PNGs so they look sharp on the full-screen reminder overlay.
- `action1Title` / `action1Prefix` / `action1Quote` / `action1Style` / `action1PingPong` / `action1RandomWeight`: Title, PNG prefix (`<prefix>_0..3.png`), speech bubble, motion style (`"normal"` | `"evil"` | `"float"` | `"shock"` | `"calm"` | `"once"`), optional `pingPong` (`true` plays `0..N-1..1` smoothly without wrap snap), and rarity weight (default `5`; higher = more common, `1` = rare SSR, `0` = situational-only) for Special Action 1.
- `action2Title` / `action2Prefix` / `action2Quote` / `action2Style` / `action2PingPong` / `action2RandomWeight`: Same for Special Action 2.
- `quotes`: Random speech bubbles on left-click and autonomous actions. Keep each quote concise (ideally ≤ 14–16 Chinese characters) and **time-neutral** (never put "早安/晚安" in `quotes`).
- `escapeQuotes`: Random speech bubbles when escaping text (35% probability).
- `crossScreenQuotes`: Random speech bubbles when following/summoned across screens (35% / 50% probability).
- `eyes`: Eye-tracking calibration on the **256×256** `idle_0_eyes.png` canvas (top-left origin, standard image pixel coordinates):
  - `left`: `[centerX, centerY, maxHorizontalTravel, maxVerticalTravel]`
  - `right`: `[centerX, centerY, maxHorizontalTravel, maxVerticalTravel]`
  - `pupilSize`: `[width, height]`
  - `leftClip` / `rightClip` *(optional)*: `[x, y, width, height]` clip rects on the 256×256 canvas to keep pupils strictly inside flat-topped or half-lidded eyes.
- `extraActions` *(optional)*: Array of additional skin-specific Easter-egg actions beyond `action1`/`action2`. Each object supports `id`, `title`, `triggerHint`, `prefix`, `frameCount` (default `4`), `fps` (default `4.8`), `duration` (default `4.0`), `quotes`, `style` (`"normal"` | `"evil"` | `"float"` | `"shock"` | `"calm"` | `"once"`), `pingPong` (default `false`), and `randomWeight` (default `1`; use `5`/`4` for R common, `2` for SR rare, `1` for SSR ultra-rare, `0` for situational-only).
- **Situational Easter-Egg Triggers** *(optional — pass `"action1"`, `"action2"`, or an `extraActions[].id`)*:
  - `greetingActionId`: Triggered on launch / skin switch (pairs with `timeGreetings` / `greeting`).
  - `doubleClickActionId`: Triggered on quick double-click (`< 0.45s`).
  - `rapidClickActionId`: Triggered on 4+ rapid clicks (`< 2.4s`) and high-speed cursor swipe startle.
  - `shakeActionId`: Triggered after vigorously shaking the pet while dragging (3+ horizontal reversals).
  - `typingBurstActionId`: Triggered on pause after 30+ keystrokes within 8 seconds.
  - `careActionId` / `careIntervalMinutes`: Triggered periodically every N minutes of continuous use (default `30`).
  - `escapeDoneActionId`: 30% chance to trigger right after finishing text avoidance.
  - `lowBatteryActionId` / `highCpuActionId` *(optional)*: System-status linkage. Defaults to `"tired"` / `"heat"`. App polls battery + CPU off the main thread; battery &lt; 20% unplugged plays the low-battery action (hysteresis exit at 25% or when plugged in; silent on desktops with no battery), and sustained high CPU plays the high-CPU action (enter ≈75% for ~7.5s, exit ≈55%). Missing frames fall back to idle + bubble only — never crash. Put matching `extraActions` with `randomWeight: 0` and 4 PNGs (`tired_0..3`, `heat_0..3`) so they also appear under `🎁 彩蛋动作` for manual preview.
- `dragPrefix` / `dragQuotes` / `shakeQuotes` *(optional)*: Dedicated drag animation frames (`<prefix>_0..3.png`, played ping-pong smoothly), drag speech bubbles, and shake-specific speech bubbles.
- `petQuotes` / `startleQuotes` / `peekQuotes` *(optional)*: Micro-interaction quotes for gentle hover petting (3+ horizontal cursor strokes over pet), high-speed cursor swipe startle, and screen-edge peek pop-out.
- `skits` *(optional)*: Array of autonomous multi-step mini skits (`[ [ { "action": "action2", "duration": 2.8, "quote": "..." }, ... ], ... ]`). Each step supports `"action"` (`"action1"` | `"action2"` | `"<extraAction.id>"` | `"sleep"` | `"idle"`), `"duration"`, and `"quote"`.
- `sleepPrefix` / `sleepQuote` / `wakeQuote` / `autoSleepSeconds` *(optional)*: Idle sleep animation frames (`<prefix>_0..3.png`, played ping-pong smoothly), status-bar trigger, wake-up quote, and automatic sleep after N seconds of inactivity.
- `floatIdle` *(optional)*: Enables gentle floating hover motion during idle and walk (ideal for ghosts/spirits/flying pets).

---

## 4. Recommended Workflow for Agents Creating a New Skin

1. **Generate or obtain artwork**:
   - Prefer a pure solid-white (`#FFFFFF`) background with bold dark outlines and no floor shadow so edge flood-fill background removal leaves zero artifacts.
   - Standard 4×6 (24-cell) or 4×4 (16-cell) sprite sheet layout:
     - Row 1: `idle_0`, `idle_1`, `type_0`, `type_1`
     - Row 2: `walk_0..3` (facing left)
     - Row 3: `<action1Prefix>_0..3`
     - Row 4: `<action2Prefix>_0..3`
     - Row 5 (optional): `move_up_0..3`
     - Row 6 (optional): `move_down_0..3`
2. **Slice, remove background & normalize to 256×256**:
   - Flood-fill from outer borders (`r > 235 && g > 235 && b > 235`) so interior white eyes/clothes are preserved.
   - **Face-anchor / body-core alignment (recommended)**: Avoid naively centering every frame by its outer bounding box when arms, flames, or accessories swing outward — that shifts the character's head left/right and makes 4-frame animations feel jittery. Instead, align frames to a shared face/body anchor (e.g., cheeks, eyes, or torso centroid) with a uniform scale factor across frames, and leave ~6–10px bottom margin.
3. **Calibrate eye tracking (optional)**:
   - Detect the two white eyeball regions and interior dark pupils in `idle_0.png`.
   - Paint over the pupils (+ 2px anti-aliased fringe) with the sampled eyeball color to produce `idle_0_eyes.png`.
   - Record the detected eye centers, safe travel radii, pupil size, and optional `leftClip`/`rightClip` in `skin.json` under `"eyes"`.
4. **Design Easter-Egg Triggers, Skits & Rarity Weights**:
   - Autonomous idle behavior naturally blends smooth 2D wandering, screen-edge peeking, multi-step `skits`, and weighted Easter-egg actions (paced by the user's `偏好设置 → 性格活跃度` setting).
   - Assign distinct `randomWeight` tiers (e.g., `R` = `4–5`, `SR` = `2`, `SSR` = `1`, situational-only = `0`), set `pingPong: true` on symmetric wave/pulse loops, and bind meaningful situational triggers (`greetingActionId`, `doubleClickActionId`, `rapidClickActionId`, `shakeActionId`, `typingBurstActionId`, `careActionId`, `escapeDoneActionId`) plus `petQuotes` / `startleQuotes` / `peekQuotes` / `skits`.
5. **Write `skin.json` & Run a Persona / Dialogue Check**:
   - **Time-awareness**: Never put time-of-day phrases (like "早安" / "不错的早晨" / "晚安") in static `quotes`, `action1Quote`, or `action2Quote`. Use `timeGreetings` (`morning` / `afternoon` / `evening` / `night`) for time-specific greetings so they stay natural at any hour.
   - **Bubble fit (length check)**: Keep every quote crisp and concise — **≤ 14 Chinese characters** recommended so it fits cleanly on a single line inside the speech bubble (although the bubble supports automatic 2-line wrapping as a safety net, single-line punchy dialogue looks sharpest).
   - **Persona fidelity**: Audit **every** quote field (`timeGreetings`, `greeting`, `action1Quote`, `action2Quote`, `quotes`, `escapeQuotes`, `crossScreenQuotes`, `dragQuotes`, `sleepQuote`, `wakeQuote`, `extraActions[].quotes`) against the character's canonical tone, catchphrases, and personality — avoid generic cute-pet clichés (e.g., "呼…呼…（摸鱼中）", "唔！谁在敲键盘？", "去哪都跟着你，伙伴") when they don't fit the character.
   - Present a quick dialogue audit to the user if adapting an existing IP/character so they can verify tone before finalizing.
6. **Write the Skin's `README.md`**:
   - Place a `README.md` inside the skin folder documenting the skin's features, **all Easter-egg actions, their situational trigger conditions, and their rarity tiers (`R` / `SR` / `SSR` / `情境限定`)** — keep trigger spoilers in the skin README rather than in the app's status bar menu.
7. **Install & Hot-Reload**:
   - Copy the skin folder to `~/Library/Application Support/PawDesk/skins/<skin-id>/` (or `assets/skins/<skin-id>/` and `PawDesk.app/Contents/Resources/assets/skins/<skin-id>/` for bundled skins).
   - Tell the user to right-click the pet → **`🎨 切换皮肤 → 🔄 重新扫描皮肤`** and select the new skin!
