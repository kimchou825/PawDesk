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
| **Special Action 1** | Optional | `<action1Prefix>_0.png` .. `_3.png` (default `bball_0..3.png` or `action1_0..3.png`) | **Skin-specific!** Only shown in the right-click menu and random triggers if these PNGs exist in this skin's folder. |
| **Special Action 2** | Optional | `<action2Prefix>_0.png` .. `_3.png` (default `dance_0..3.png` or `action2_0..3.png`) | **Skin-specific!** Only shown in the right-click menu, random triggers, and drag animation if these PNGs exist in this skin's folder. |
| **Menu Bar Icon** | Optional | Any PNG referenced by `menuBarIconImage` (e.g. `menubar_icon.png`) | Recommended 36×36 RGBA PNG (displayed at 18×18 pt in the macOS menu bar). |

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
- `greeting`: Speech bubble shown on startup or immediately after switching to this skin. Leave empty `""` or omit for no greeting bubble.
- `action1Title` / `action1Prefix` / `action1Quote`: Menu title, PNG filename prefix (`<prefix>_0.png`..`_3.png`), and speech bubble for Special Action 1. Only appears if matching PNGs exist.
- `action2Title` / `action2Prefix` / `action2Quote`: Same for Special Action 2.
- `quotes`: Random speech bubbles on left-click (100%) and autonomous special actions (50%). Keep each quote ≤ 12 Chinese characters so it fits cleanly in the bubble.
- `escapeQuotes`: Random speech bubbles when escaping text (35% probability).
- `crossScreenQuotes`: Random speech bubbles when following/summoned across screens (35% / 50% probability).
- `eyes`: Eye-tracking calibration on the **256×256** `idle_0_eyes.png` canvas (top-left origin, standard image pixel coordinates):
  - `left`: `[centerX, centerY, maxHorizontalTravel, maxVerticalTravel]`
  - `right`: `[centerX, centerY, maxHorizontalTravel, maxVerticalTravel]`
  - `pupilSize`: `[width, height]`
  - `leftClip` / `rightClip` *(optional)*: `[x, y, width, height]` clip rects on the 256×256 canvas to keep pupils strictly inside flat-topped or half-lidded eyes.
- `extraActions` *(optional)*: Array of additional skin-specific actions beyond `action1`/`action2`. Each object supports `id`, `title`, `prefix`, `frameCount` (default `4`), `fps` (default `4.8`), `duration` (default `4.0`), `quotes`, `style` (`"normal"` | `"evil"` | `"float"` | `"shock"` | `"calm"`), and `randomWeight` (default `1`; `0` for menu / rapid-click only).
- `action1Style` / `action2Style` *(optional)*: Animation motion style for Action 1 / Action 2 (`"normal"` | `"evil"` | `"float"` | `"shock"` | `"calm"`).
- `dragPrefix` / `dragQuotes` *(optional)*: Dedicated drag animation frames (`<prefix>_0..N.png`) and drag speech bubbles (falls back to Action 2 when omitted).
- `sleepPrefix` / `sleepQuote` / `wakeQuote` / `autoSleepSeconds` *(optional)*: Idle sleep animation frames, menu trigger, and automatic sleep after N seconds of inactivity.
- `rapidClickActionId` *(optional)*: Action `id` from `extraActions` triggered when the user clicks the pet 4 times within 2.4 seconds.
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
   - Crop each frame to its tight bounding box, scale to fit `236×236` with Lanczos resampling, and paste bottom-centered (`oy = 256 - h - 6`) onto a `256×256` transparent canvas.
3. **Calibrate eye tracking (optional)**:
   - Detect the two white eyeball regions and interior dark pupils in `idle_0.png`.
   - Paint over the pupils (+ 2px anti-aliased fringe) with the sampled eyeball color to produce `idle_0_eyes.png`.
   - Record the detected eye centers, safe travel radii, and pupil size in `skin.json` under `"eyes"`.
4. **Write `skin.json`** with the skin's custom `name`, `menuBarIcon` (or `menuBarIconImage`), `action1*` / `action2*`, and character-fitting `quotes`.
5. **Install & Hot-Reload**:
   - Copy the skin folder to `~/Library/Application Support/PawDesk/skins/<skin-id>/`.
   - Tell the user to right-click the pet → **`🎨 切换皮肤 → 🔄 重新扫描皮肤`** and select the new skin!
