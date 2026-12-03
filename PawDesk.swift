import Cocoa
import ApplicationServices
import ScreenCaptureKit
import Vision

struct SkinEyeConfig: Codable {
    var left: [Double]?      // [cx, cy, maxRX, maxRY] on 256x256 canvas
    var right: [Double]?     // [cx, cy, maxRX, maxRY] on 256x256 canvas
    var pupilSize: [Double]? // [w, h] on 256x256 canvas
    var leftClip: [Double]?  // Optional [x, y, w, h] sclera clip rect on 256x256 canvas (top-left origin)
    var rightClip: [Double]? // Optional [x, y, w, h] sclera clip rect on 256x256 canvas (top-left origin)
}

struct SkinExtraActionConfig: Codable {
    var id: String?
    var title: String
    var triggerHint: String? // Shown in menu bar's Easter Egg submenu (e.g. "连打30字")
    var prefix: String
    var frameCount: Int?
    var fps: Double?
    var duration: Double?
    var quotes: [String]?
    var style: String?       // "normal" | "evil" | "float" | "shock" | "calm" | "once"
    var pingPong: Bool?      // Play 0..N-1..1 smoothly without wrap snap
    var randomWeight: Int?   // Default 1; set 0 for situational/easter-egg trigger only
}

struct SkinSkitStepConfig: Codable {
    var action: String       // "action1" | "action2" | "<extraAction.id>" | "sleep" | "idle"
    var duration: Double?
    var quote: String?
}

struct LoadedExtraAction {
    let id: String
    let title: String
    let triggerHint: String?
    let frames: [NSImage]
    let fps: Double
    let duration: TimeInterval
    let quotes: [String]
    let style: String
    let pingPong: Bool
    let randomWeight: Int
}

struct SkinTimeGreetings: Codable {
    var morning: String?    // 05:00 - 11:59
    var afternoon: String?  // 12:00 - 17:59
    var evening: String?    // 18:00 - 22:59
    var night: String?      // 23:00 - 04:59
}

struct SkinReminderConfig: Codable {
    var prefix: String
    var focusPrefix: String?
    var focusQuote: String
    var waterQuote: String
}

private enum ReminderKind: Int, CaseIterable {
    case focus, water

    static let minuteOptions = Array(stride(from: 5, through: 120, by: 5))

    var defaultMinutes: Int { self == .focus ? 25 : 45 }
    var durationKey: String { self == .focus ? "focusReminderMinutes" : "waterReminderMinutes" }
    var repeatKey: String { self == .focus ? "focusReminderRepeat" : "waterReminderRepeat" }

    var configuredMinutes: Int {
        let saved = UserDefaults.standard.integer(forKey: durationKey)
        return Self.minuteOptions.contains(saved) ? saved : defaultMinutes
    }
    var isRepeating: Bool {
        UserDefaults.standard.bool(forKey: repeatKey)
    }
    var name: String { self == .focus ? "专注" : "喝水" }
    var symbol: String { self == .focus ? "timer" : "drop" }
    var fallbackQuote: String {
        self == .focus ? "专注结束，站起来活动一下！" : "该喝水啦，先喝口水吧！"
    }
}

struct SkinConfig: Codable {
    var name: String?
    var menuBarIcon: String?      // Emoji or short text for macOS menu bar (e.g. "🏀", default "🐾")
    var menuBarIconImage: String? // Optional PNG filename in skin dir (e.g. "menubar_icon.png", 36x36)
    var greeting: String?
    var timeGreetings: SkinTimeGreetings? // Optional time-of-day greetings overriding `greeting`
    var reminders: SkinReminderConfig?
    var action1Title: String?     // Shown in menu bar Easter Egg submenu ONLY if action1 frames exist
    var action1TriggerHint: String?
    var action1Prefix: String?    // Default "bball" (also checks "action1")
    var action1Quote: String?
    var action1Style: String?     // Optional motion style: "normal" | "evil" | "float" | "shock" | "calm"
    var action1PingPong: Bool?
    var action1RandomWeight: Int? // Default 5 (higher = more common, 1 = rare SSR, 0 = trigger-only)
    var action2Title: String?     // Shown in menu bar Easter Egg submenu ONLY if action2 frames exist
    var action2TriggerHint: String?
    var action2Prefix: String?    // Default "dance" (also checks "action2")
    var action2Quote: String?
    var action2Style: String?     // Optional motion style: "normal" | "evil" | "float" | "shock" | "calm"
    var action2PingPong: Bool?
    var action2RandomWeight: Int? // Default 5
    var quotes: [String]?
    var escapeQuotes: [String]?
    var crossScreenQuotes: [String]?
    var eyes: SkinEyeConfig?
    // Optional extended capabilities (100% backward compatible when omitted)
    var extraActions: [SkinExtraActionConfig]?
    var dragPrefix: String?
    var dragQuotes: [String]?
    var rageTypePrefix: String?
    var shakeQuotes: [String]?
    var sleepPrefix: String?
    var sleepQuote: String?
    var wakeQuote: String?
    var autoSleepSeconds: Double?
    var greetingActionId: String?     // Triggered on launch / skin switch / cross-screen arrival
    var doubleClickActionId: String?  // Triggered on quick double-click (< 0.45s)
    var rapidClickActionId: String?   // Triggered on 4+ rapid clicks (< 2.4s)
    var shakeActionId: String?        // Triggered after vigorously shaking pet while dragging
    var typingBurstActionId: String?  // Triggered after pausing from 30+ keystrokes in 8s
    var careActionId: String?         // Triggered periodically every careIntervalMinutes
    var careIntervalMinutes: Double?  // Default 30 minutes when careActionId is set
    var escapeDoneActionId: String?   // Optional 30% trigger upon finishing text avoidance
    var petQuotes: [String]?          // Hover petting back-and-forth quotes
    var startleQuotes: [String]?      // High-speed mouse swipe startle quotes
    var peekQuotes: [String]?         // Screen-edge peek pop-out quotes
    var skits: [[SkinSkitStepConfig]]? // Autonomous multi-step mini skits
    var floatIdle: Bool?
}

struct SkinEntry {
    let id: String
    let name: String
    let path: String
    let config: SkinConfig?
}

enum PetState: Equatable {
    case idle
    case walk
    case basketball
    case dance
    case extraAction(Int)
    case sleep
    case peek
    case typing
}

enum ActivityLevel: String, CaseIterable {
    case quiet = "quiet"
    case normal = "normal"
    case lively = "lively"

    var title: String {
        switch self {
        case .quiet: return "安静陪伴"
        case .normal: return "正常活泼"
        case .lively: return "戏精整活"
        }
    }

    var idleWaitRange: ClosedRange<Double> {
        switch self {
        case .quiet: return 40.0...70.0
        case .normal: return 11.0...22.0
        case .lively: return 6.0...12.0
        }
    }
}

class PetView: NSView {
    var currentImage: NSImage?
    var faceLeft: Bool = false
    var bobOffset: CGFloat = 0
    var shakeOffsetX: CGFloat = 0
    var horizontalShift: CGFloat = 0
    var tiltAngle: CGFloat = 0
    var scaleX: CGFloat = 1.0
    var scaleY: CGFloat = 1.0
    var topBendX: CGFloat = 0      // Dynamic screen-space horizontal bend on top wispy flame (e.g. during drag)
    var topStretchY: CGFloat = 0   // Dynamic vertical stretch on top wispy flame (e.g. pulling downward)
    var bubbleText: String?
    var bubbleAlpha: CGFloat = 1.0
    var bubbleLiftY: CGFloat = 0
    var reminderText: String?
    var trackEyes: Bool = false
    var mouseScreenPos: NSPoint = .zero
    var eyeConfig: SkinEyeConfig? = nil
    var isTyping: Bool = false
    var typingHand: Int = 0 // 0 = left paw down, 1 = right paw down
    var rageComboCount: Int = 0 // >= 100 triggers flaming rage-typing badge
    // Cross-screen mirror rendering support (draws the clipped half on the adjacent monitor)
    var virtualBoundsSize: NSSize? = nil
    var virtualWinOrigin: NSPoint? = nil
    var renderOffset: NSPoint = .zero
    private var warpPixelCache: [ObjectIdentifier: (w: Int, h: Int, data: [UInt8])] = [:]

    override var isFlipped: Bool { false }

    func clearWarpCache() {
        warpPixelCache.removeAll()
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        NSColor.clear.set()
        dirtyRect.fill()

        let drawBounds = virtualBoundsSize.map { NSRect(origin: .zero, size: $0) } ?? bounds
        NSGraphicsContext.saveGraphicsState()
        if renderOffset != .zero {
            let shift = NSAffineTransform()
            shift.translateX(by: renderOffset.x, yBy: renderOffset.y)
            shift.concat()
        }

        let imgSize = min(drawBounds.width - 8, drawBounds.height - 44)
        let imgX = (drawBounds.width - imgSize) / 2 + shakeOffsetX + horizontalShift
        let imgRect = NSRect(x: imgX, y: 6 + bobOffset, width: imgSize, height: imgSize)

        if let img = currentImage {
            NSGraphicsContext.saveGraphicsState()
            let transform = NSAffineTransform()
            let cx = imgRect.midX
            let anchorY = imgRect.minY + imgRect.height * 0.38
            transform.translateX(by: cx, yBy: anchorY)
            transform.rotate(byDegrees: tiltAngle)
            let sx = (faceLeft ? -1.0 : 1.0) * scaleX
            transform.scaleX(by: sx, yBy: scaleY)
            transform.translateX(by: -cx, yBy: -anchorY)
            transform.concat()

            drawSpriteWithTopBend(img, in: imgRect)
            NSGraphicsContext.restoreGraphicsState()

            if trackEyes, let winOrigin = virtualWinOrigin ?? window?.frame.origin {
                drawTrackedPupils(in: imgRect, winOrigin: winOrigin)
            }

            if isTyping {
                drawKeyboardAndPaws(in: imgRect)
            }
        }

        if rageComboCount >= 100 {
            drawRageComboBadge(count: rageComboCount, near: imgRect, in: drawBounds)
        }

        if let rem = reminderText, !rem.isEmpty {
            drawSpeechBubble(text: rem, in: drawBounds, alpha: 1.0, liftY: 0)
        } else if let text = bubbleText, !text.isEmpty, bubbleAlpha > 0.02 {
            drawSpeechBubble(text: text, in: drawBounds, alpha: bubbleAlpha, liftY: bubbleLiftY)
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    private func drawRageComboBadge(count: Int, near imgRect: NSRect, in canvasBounds: NSRect) {
        let label = "🔥 \(count)"
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold),
            .foregroundColor: NSColor.white
        ]
        let str = NSAttributedString(string: label, attributes: attrs)
        let sz = str.size()
        let padX: CGFloat = 7
        let padY: CGFloat = 2.5
        let bw = sz.width + padX * 2
        let bh = sz.height + padY * 2
        let bx = min(canvasBounds.width - bw - 4, imgRect.maxX - bw * 0.65)
        let by = min(canvasBounds.height - bh - 36, imgRect.maxY - bh * 0.75)
        let rect = NSRect(x: bx, y: by, width: bw, height: bh)
        let path = NSBezierPath(roundedRect: rect, xRadius: bh / 2, yRadius: bh / 2)
        NSColor(calibratedRed: 0.96, green: 0.34, blue: 0.12, alpha: 0.94).setFill()
        path.fill()
        NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.32, alpha: 0.95).setStroke()
        path.lineWidth = 1.2
        path.stroke()
        str.draw(in: NSRect(x: rect.minX + padX, y: rect.minY + padY, width: sz.width, height: sz.height))
    }

    private func cachedRGBA(for img: NSImage) -> (w: Int, h: Int, data: [UInt8])? {
        let key = ObjectIdentifier(img)
        if let hit = warpPixelCache[key] { return hit }
        guard let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let w = cg.width, h = cg.height
        guard w > 0 && h > 0 else { return nil }
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let cs = CGColorSpaceCreateDeviceRGB()
        let info = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        guard let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: cs, bitmapInfo: info) else {
            return nil
        }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        if warpPixelCache.count >= 24 { warpPixelCache.removeAll() }
        let entry = (w, h, data)
        warpPixelCache[key] = entry
        return entry
    }

    private func drawSpriteWithTopBend(_ img: NSImage, in imgRect: NSRect) {
        guard (abs(topBendX) >= 0.45 || abs(topStretchY) >= 0.45),
              let src = cachedRGBA(for: img) else {
            img.draw(in: imgRect, from: .zero, operation: .sourceOver, fraction: 1.0)
            return
        }
        let localBendX = faceLeft ? -topBendX : topBendX
        let w = src.w, h = src.h
        let splitRow = Int(Double(h) * 0.46) // Top 46% is the wispy flame; lower 54% (face & arms) stays 100% untouched
        let bendPx = max(-Double(w) * 0.34, min(Double(w) * 0.34, Double(localBendX) * Double(w) / Double(max(1.0, imgRect.width))))
        let stretchPx = Double(topStretchY) * Double(h) / Double(max(1.0, imgRect.height))
        let vScale = max(0.75, min(1.35, 1.0 + stretchPx / Double(max(1, splitRow))))

        var out = src.data
        src.data.withUnsafeBufferPointer { sBuf in
            out.withUnsafeMutableBufferPointer { dBuf in
                for y in 0..<splitRow {
                    let u = Double(splitRow - y) / Double(splitRow)
                    let srcYF = Double(splitRow) - Double(splitRow - y) / vScale
                    let sy0 = Int(floor(srcYF))
                    let fy = srcYF - Double(sy0)
                    let shiftX = bendPx * pow(u, 1.65)
                    let rowOff = y * w * 4
                    for x in 0..<w {
                        let srcXF = Double(x) - shiftX
                        let sx0 = Int(floor(srcXF))
                        let fx = srcXF - Double(sx0)
                        let dst = rowOff + x * 4
                        if sy0 < -1 || sy0 >= h || sx0 < -1 || sx0 >= w {
                            dBuf[dst] = 0; dBuf[dst + 1] = 0; dBuf[dst + 2] = 0; dBuf[dst + 3] = 0
                            continue
                        }
                        let w00 = (1.0 - fx) * (1.0 - fy)
                        let w10 = fx * (1.0 - fy)
                        let w01 = (1.0 - fx) * fy
                        let w11 = fx * fy
                        @inline(__always) func sample(_ px: Int, _ py: Int, _ c: Int) -> Double {
                            if px < 0 || px >= w || py < 0 || py >= h { return 0.0 }
                            return Double(sBuf[(py * w + px) * 4 + c])
                        }
                        for c in 0..<4 {
                            let v = sample(sx0, sy0, c) * w00
                                + sample(sx0 + 1, sy0, c) * w10
                                + sample(sx0, sy0 + 1, c) * w01
                                + sample(sx0 + 1, sy0 + 1, c) * w11
                            dBuf[dst + c] = UInt8(max(0, min(255, Int(v + 0.5))))
                        }
                    }
                }
            }
        }
        let cs = CGColorSpaceCreateDeviceRGB()
        let info = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        if let provider = CGDataProvider(data: Data(out) as CFData),
           let warped = CGImage(
            width: w, height: h,
            bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
            space: cs, bitmapInfo: CGBitmapInfo(rawValue: info),
            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
           ) {
            NSImage(cgImage: warped, size: imgRect.size).draw(in: imgRect, from: .zero, operation: .sourceOver, fraction: 1.0)
        } else {
            img.draw(in: imgRect, from: .zero, operation: .sourceOver, fraction: 1.0)
        }
    }

    private func drawTrackedPupils(in imgRect: NSRect, winOrigin: NSPoint) {
        let l = eyeConfig?.left ?? [109.0, 93.0, 5.0, 6.5]
        let r = eyeConfig?.right ?? [142.0, 93.0, 5.0, 6.5]
        let ps = eyeConfig?.pupilSize ?? [12.0, 12.5]
        let lcx = CGFloat(l.count > 0 ? l[0] : 109.0), lcy = CGFloat(l.count > 1 ? l[1] : 93.0)
        let lrx = CGFloat(l.count > 2 ? l[2] : 5.0), lry = CGFloat(l.count > 3 ? l[3] : 6.5)
        let rcx = CGFloat(r.count > 0 ? r[0] : 142.0), rcy = CGFloat(r.count > 1 ? r[1] : 93.0)
        let rrx = CGFloat(r.count > 2 ? r[2] : 5.0), rry = CGFloat(r.count > 3 ? r[3] : 6.5)
        let eyes: [(nx: CGFloat, ny: CGFloat, maxRX: CGFloat, maxRY: CGFloat, clip: [Double]?)] = [
            (lcx / 256.0, 1.0 - lcy / 256.0, lrx / 256.0, lry / 256.0, eyeConfig?.leftClip),
            (rcx / 256.0, 1.0 - rcy / 256.0, rrx / 256.0, rry / 256.0, eyeConfig?.rightClip)
        ]
        let pupilW = max(2.4, imgRect.width * (CGFloat(ps.count > 0 ? ps[0] : 12.0) / 256.0))
        let pupilH = max(2.4, imgRect.height * (CGFloat(ps.count > 1 ? ps[1] : 12.5) / 256.0))

        NSGraphicsContext.saveGraphicsState()
        let transform = NSAffineTransform()
        let cx = imgRect.midX
        let anchorY = imgRect.minY + imgRect.height * 0.38
        transform.translateX(by: cx, yBy: anchorY)
        transform.rotate(byDegrees: tiltAngle)
        transform.scaleX(by: scaleX, yBy: scaleY)
        transform.translateX(by: -cx, yBy: -anchorY)
        transform.concat()

        NSColor(calibratedRed: 0.10, green: 0.09, blue: 0.09, alpha: 1.0).setFill()

        for eye in eyes {
            let nx = faceLeft ? (1.0 - eye.nx) : eye.nx
            let ex = imgRect.minX + nx * imgRect.width
            let ey = imgRect.minY + eye.ny * imgRect.height

            let screenEX = winOrigin.x + ex
            let screenEY = winOrigin.y + ey
            let dx = mouseScreenPos.x - screenEX
            let dy = mouseScreenPos.y - screenEY
            let dist = hypot(dx, dy)
            let factor = min(1.0, dist / 120.0)
            let angle = atan2(dy, dx)

            let px = ex + cos(angle) * (eye.maxRX * imgRect.width) * factor
            let py = ey + sin(angle) * (eye.maxRY * imgRect.height) * factor

            let pRect = NSRect(x: px - pupilW / 2, y: py - pupilH / 2, width: pupilW, height: pupilH)
            if let clip = eye.clip, clip.count == 4 {
                let cLeft = CGFloat(clip[0]) / 256.0
                let cyTop = CGFloat(clip[1]) / 256.0
                let cw = CGFloat(clip[2]) / 256.0
                let ch = CGFloat(clip[3]) / 256.0
                let clipMinX = faceLeft
                    ? (imgRect.minX + (1.0 - cLeft - cw) * imgRect.width)
                    : (imgRect.minX + cLeft * imgRect.width)
                let clipRect = NSRect(
                    x: clipMinX,
                    y: imgRect.minY + (1.0 - cyTop - ch) * imgRect.height,
                    width: cw * imgRect.width,
                    height: ch * imgRect.height
                )
                NSGraphicsContext.saveGraphicsState()
                NSBezierPath(roundedRect: clipRect, xRadius: clipRect.height * 0.45, yRadius: clipRect.height * 0.45).addClip()
                NSBezierPath(ovalIn: pRect).fill()
                NSGraphicsContext.restoreGraphicsState()
            } else {
                NSBezierPath(ovalIn: pRect).fill()
            }
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    private func drawKeyboardAndPaws(in imgRect: NSRect) {
        let kbW = imgRect.width * 0.78
        let kbH = imgRect.height * 0.16
        let kbX = imgRect.midX - kbW / 2
        let kbY = imgRect.minY + imgRect.height * 0.04
        let kbRect = NSRect(x: kbX, y: kbY, width: kbW, height: kbH)

        // Keyboard base
        let basePath = NSBezierPath(roundedRect: kbRect, xRadius: 7, yRadius: 7)
        NSColor(calibratedRed: 0.22, green: 0.23, blue: 0.27, alpha: 0.97).setFill()
        basePath.fill()
        NSColor(calibratedRed: 0.10, green: 0.10, blue: 0.12, alpha: 1.0).setStroke()
        basePath.lineWidth = 2.0
        basePath.stroke()

        // Keycaps (2 rows x 6 cols)
        let cols = 6
        let rows = 2
        let padX = kbW * 0.06
        let padY = kbH * 0.16
        let gapX = kbW * 0.025
        let gapY = kbH * 0.14
        let keyW = (kbW - padX * 2 - gapX * CGFloat(cols - 1)) / CGFloat(cols)
        let keyH = (kbH - padY * 2 - gapY * CGFloat(rows - 1)) / CGFloat(rows)

        for r in 0..<rows {
            for c in 0..<cols {
                let kx = kbX + padX + CGFloat(c) * (keyW + gapX)
                let ky = kbY + padY + CGFloat(r) * (keyH + gapY)
                let isPressed = (typingHand == 0 && c == 1 && r == 1) || (typingHand == 1 && c == 4 && r == 1)
                let keyRect = NSRect(x: kx, y: ky, width: keyW, height: keyH)
                let keyPath = NSBezierPath(roundedRect: keyRect, xRadius: 2.5, yRadius: 2.5)
                if isPressed {
                    NSColor(calibratedRed: 1.0, green: 0.80, blue: 0.22, alpha: 1.0).setFill()
                } else {
                    NSColor(calibratedRed: 0.92, green: 0.93, blue: 0.95, alpha: 1.0).setFill()
                }
                keyPath.fill()
            }
        }

        // Two cute yellow tapping paws synced with keystrokes
        let pawW = imgRect.width * 0.13
        let pawH = imgRect.height * 0.10
        let leftPawY = kbY + kbH - (typingHand == 0 ? pawH * 0.65 : -pawH * 0.15)
        let rightPawY = kbY + kbH - (typingHand == 1 ? pawH * 0.65 : -pawH * 0.15)

        let leftPaw = NSRect(x: kbX + kbW * 0.18, y: leftPawY, width: pawW, height: pawH)
        let rightPaw = NSRect(x: kbX + kbW * 0.69, y: rightPawY, width: pawW, height: pawH)

        for paw in [leftPaw, rightPaw] {
            let p = NSBezierPath(ovalIn: paw)
            NSColor(calibratedRed: 1.0, green: 0.83, blue: 0.18, alpha: 1.0).setFill()
            p.fill()
            NSColor(calibratedRed: 0.12, green: 0.10, blue: 0.10, alpha: 1.0).setStroke()
            p.lineWidth = 2.0
            p.stroke()
        }
    }

    private func drawSpeechBubble(text: String, in canvasBounds: NSRect, alpha: CGFloat = 1.0, liftY: CGFloat = 0) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byWordWrapping

        let padX: CGFloat = 12
        let maxBubbleW = canvasBounds.width - 6
        let maxTextW = max(40, maxBubbleW - padX * 2)

        var fontSize: CGFloat = 12
        var attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: fontSize, weight: .semibold),
            .foregroundColor: NSColor(calibratedRed: 0.12, green: 0.12, blue: 0.14, alpha: alpha),
            .paragraphStyle: paragraph
        ]
        var attrStr = NSAttributedString(string: text, attributes: attrs)
        let singleSize = attrStr.size()

        var drawSize: NSSize
        var padY: CGFloat = 5
        if singleSize.width <= maxTextW {
            drawSize = NSSize(width: ceil(singleSize.width), height: ceil(singleSize.height))
        } else {
            // Auto-wrap onto 2 lines at 11pt so longer quotes never overflow the bubble box
            fontSize = 11
            paragraph.lineSpacing = 1.5
            attrs[.font] = NSFont.systemFont(ofSize: fontSize, weight: .semibold)
            attrs[.paragraphStyle] = paragraph
            attrStr = NSAttributedString(string: text, attributes: attrs)
            let wrapped = attrStr.boundingRect(
                with: NSSize(width: maxTextW, height: 34),
                options: [.usesLineFragmentOrigin, .usesFontLeading]
            )
            drawSize = NSSize(width: ceil(min(maxTextW, wrapped.width)), height: ceil(min(32, wrapped.height)))
            padY = 4
        }

        let bubbleW = min(maxBubbleW, drawSize.width + padX * 2)
        let bubbleH = drawSize.height + padY * 2
        let bubbleX = (canvasBounds.width - bubbleW) / 2
        let bubbleY = canvasBounds.height - bubbleH - 2 + liftY

        let bubbleRect = NSRect(x: bubbleX, y: bubbleY, width: bubbleW, height: bubbleH)
        let path = NSBezierPath(roundedRect: bubbleRect, xRadius: 10, yRadius: 10)

        NSColor(calibratedWhite: 1.0, alpha: 0.94 * alpha).setFill()
        path.fill()
        NSColor(calibratedRed: 0.15, green: 0.15, blue: 0.18, alpha: 0.85 * alpha).setStroke()
        path.lineWidth = 1.5
        path.stroke()

        let textRect = NSRect(
            x: bubbleRect.minX + (bubbleW - drawSize.width) / 2,
            y: bubbleRect.minY + (bubbleH - drawSize.height) / 2,
            width: drawSize.width,
            height: drawSize.height
        )
        attrStr.draw(with: textRect, options: [.usesLineFragmentOrigin, .usesFontLeading])
    }
}

class ReminderOverlayView: NSView {
    let isWater: Bool
    let frames: [NSImage]
    var startTime: Date = Date()
    private struct Particle {
        var x: CGFloat      // normalized 0..1
        var y: CGFloat      // normalized 0..1
        var radius: CGFloat
        var speed: CGFloat
        var phase: CGFloat
        var alpha: CGFloat
    }
    private var particles: [Particle] = []

    init(frame: NSRect, isWater: Bool, frames: [NSImage]) {
        self.isWater = isWater
        self.frames = frames
        super.init(frame: frame)
        for _ in 0..<28 {
            particles.append(Particle(
                x: CGFloat.random(in: 0.04...0.96),
                y: CGFloat.random(in: 0.0...1.0),
                radius: CGFloat.random(in: 5...18),
                speed: CGFloat.random(in: 0.04...0.11),
                phase: CGFloat.random(in: 0...(2 * .pi)),
                alpha: CGFloat.random(in: 0.18...0.52)
            ))
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        let elapsed = CGFloat(max(0, Date().timeIntervalSince(startTime)))
        let w = bounds.width
        let h = bounds.height

        // 1. Soft full-screen translucent backdrop
        let bgColor = isWater
            ? NSColor(calibratedRed: 0.04, green: 0.10, blue: 0.18, alpha: 0.48)
            : NSColor(calibratedRed: 0.08, green: 0.07, blue: 0.16, alpha: 0.48)
        bgColor.setFill()
        bounds.fill()

        // 2. Full-screen animated waves (for water) or soft radiant glow (for focus)
        if isWater {
            let rise = min(1.0, elapsed / 0.65)
            let baseH1 = h * 0.20 * rise
            let baseH2 = h * 0.14 * rise
            drawWave(baseY: baseH1, amp: 18, freq: 2.2, phase: elapsed * 2.1,
                     color: NSColor(calibratedRed: 0.20, green: 0.66, blue: 0.98, alpha: 0.24))
            drawWave(baseY: baseH2, amp: 14, freq: 3.1, phase: -elapsed * 2.8 + 1.2,
                     color: NSColor(calibratedRed: 0.38, green: 0.82, blue: 1.0, alpha: 0.30))
        } else {
            let glowR = min(w, h) * 0.42
            let center = NSPoint(x: w / 2, y: h * 0.56)
            if let grad = NSGradient(colors: [
                NSColor(calibratedRed: 1.0, green: 0.82, blue: 0.35, alpha: 0.28),
                NSColor(calibratedRed: 1.0, green: 0.72, blue: 0.25, alpha: 0.0)
            ]) {
                grad.draw(fromCenter: center, radius: 10, toCenter: center, radius: glowR, options: [])
            }
        }

        // 3. Rising bubbles / sparkles across full screen
        for p in particles {
            let ny = (p.y + elapsed * p.speed).truncatingRemainder(dividingBy: 1.08) - 0.04
            let nx = p.x + sin(elapsed * 1.8 + p.phase) * 0.015
            let cx = nx * w
            let cy = ny * h
            let r = p.radius
            if isWater {
                let rect = NSRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
                NSColor(calibratedRed: 0.68, green: 0.91, blue: 1.0, alpha: p.alpha * 0.45).setFill()
                NSBezierPath(ovalIn: rect).fill()
                NSColor(calibratedRed: 0.88, green: 0.97, blue: 1.0, alpha: p.alpha).setStroke()
                let ring = NSBezierPath(ovalIn: rect)
                ring.lineWidth = 1.4
                ring.stroke()
                let hl = NSRect(x: cx - r * 0.45, y: cy + r * 0.15, width: r * 0.35, height: r * 0.35)
                NSColor(calibratedWhite: 1.0, alpha: p.alpha * 1.1).setFill()
                NSBezierPath(ovalIn: hl).fill()
            } else {
                let twinkle = 0.5 + 0.5 * sin(elapsed * 4.0 + p.phase)
                let rect = NSRect(x: cx - r * 0.5, y: cy - r * 0.5, width: r, height: r)
                NSColor(calibratedRed: 1.0, green: 0.90, blue: 0.48, alpha: p.alpha * twinkle).setFill()
                NSBezierPath(ovalIn: rect).fill()
            }
        }

        // 4. Center hero animated pet (crisp 340x340 with gentle entrance spring + floating bob)
        if !frames.isEmpty {
            let frameIdx = Int(elapsed * 4.2) % frames.count
            let img = frames[frameIdx]
            let spring = min(1.0, elapsed / 0.32)
            let easeOut = 1.0 - pow(1.0 - spring, 3.0)
            let baseSize = min(340, min(w, h) * 0.44)
            let drawSize = baseSize * (0.72 + 0.28 * easeOut)
            let bob = sin(elapsed * 3.4) * 8.0
            let imgRect = NSRect(
                x: (w - drawSize) / 2,
                y: h * 0.46 - drawSize * 0.32 + bob,
                width: drawSize,
                height: drawSize
            )
            img.draw(in: imgRect, from: .zero, operation: .sourceOver, fraction: 1.0)
        }
    }

    private func drawWave(baseY: CGFloat, amp: CGFloat, freq: CGFloat, phase: CGFloat, color: NSColor) {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 0, y: 0))
        let steps = 48
        for i in 0...steps {
            let t = CGFloat(i) / CGFloat(steps)
            let x = t * bounds.width
            let y = baseY + sin(t * .pi * 2.0 * freq + phase) * amp
            path.line(to: NSPoint(x: x, y: y))
        }
        path.line(to: NSPoint(x: bounds.width, y: 0))
        path.close()
        color.setFill()
        path.fill()
    }
}

class PetWindow: NSWindow {
    override var canBecomeKey: Bool { true }
}

class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var window: PetWindow!
    var petView: PetView!
    var mirrorWindow: NSPanel!
    var mirrorPetView: PetView!
    var statusItem: NSStatusItem!

    var idleFrames: [NSImage] = []
    var idleEyesImg: NSImage?
    var typeFrames: [NSImage] = []
    var rageTypeFrames: [NSImage] = []
    var walkFrames: [NSImage] = []
    var moveUpFrames: [NSImage] = []
    var moveDownFrames: [NSImage] = []
    var basketballFrames: [NSImage] = []
    var danceFrames: [NSImage] = []
    var extraActions: [LoadedExtraAction] = []
    var dragFrames: [NSImage] = []
    var sleepFrames: [NSImage] = []
    private var reminderFrames: [NSImage] = []
    private var focusReminderFrames: [NSImage] = []
    private var reminderConfig: SkinReminderConfig?
    private var reminderDeadlines: [ReminderKind: Date] = [:]
    private var presentedReminder: (kind: ReminderKind, start: Date)?
    private let reminderDisplayDuration: TimeInterval = 8
    var reminderBannerPanel: NSPanel?
    private var reminderOverlayTimer: Timer?
    private var reminderOverlayKind: ReminderKind?

    var state: PetState = .idle
    var stateStartTick: Double = 0
    var autoWalk: Bool = true
    var avoidText: Bool = (UserDefaults.standard.object(forKey: "avoidTextEnabled") as? Bool) ?? true
    var screenCaptureFailed: Bool = false
    var followMouseScreen: Bool = true
    var hideInScreenShare: Bool = (UserDefaults.standard.object(forKey: "hideInScreenShareEnabled") as? Bool) ?? true
    var hideInFullscreen: Bool = (UserDefaults.standard.object(forKey: "hideInFullscreenEnabled") as? Bool) ?? true
    var isHiddenForFullscreen: Bool = false
    var lastFullscreenCheckTime: Date = .distantPast
    var activityLevel: ActivityLevel = ActivityLevel(rawValue: UserDefaults.standard.string(forKey: "activityLevel") ?? "") ?? .normal
    var mouseOtherScreenSince: Date? = nil
    var lastTextCheckTime: Date = .distantPast
    var isCheckingText: Bool = false
    var isEscapingText: Bool = false
    var escapeTarget: NSPoint? = nil
    var walkWaypoints: [NSPoint] = []
    var wanderTarget: NSPoint? = nil
    var wanderStartDist: CGFloat = 1.0
    var peekOnRightEdge: Bool = true
    var peekEndTime: Date? = nil
    var direction: CGFloat = 1.0
    var tick: Double = 0
    let frameDT: Double = 1.0 / 60.0
    var smoothBob: CGFloat = 0
    var smoothTilt: CGFloat = 0
    var smoothShakeX: CGFloat = 0
    var smoothPeekShift: CGFloat = 0
    var springScaleX: CGFloat = 1.0
    var springScaleY: CGFloat = 1.0
    var springVelX: CGFloat = 0
    var springVelY: CGFloat = 0
    var topBendX: CGFloat = 0
    var topBendVelX: CGFloat = 0
    var topStretchY: CGFloat = 0
    var topStretchVelY: CGFloat = 0
    var nextBlinkTick: Double = 3.2
    var pendingDoubleBlink: Bool = false
    var bubbleStartTime: Date = .distantPast
    var actionEndTime: Date?
    var typingEndTime: Date?
    var typingHand: Int = 0
    var skitQueue: [SkinSkitStepConfig] = []
    var globalKeyMonitor: Any?
    var eventTap: CFMachPort?
    var nextIdleWalkSwitch: Date = Date().addingTimeInterval(Double.random(in: 12...20))
    var bubbleEndTime: Date?
    var lastActivityTime: Date = Date()
    var recentClickTimes: [Date] = []

    var isDragging: Bool = false
    var dragStartMouse: NSPoint = .zero
    var dragStartOrigin: NSPoint = .zero
    var lastDragMouse: NSPoint = .zero
    var dragVelX: CGFloat = 0
    var dragVelY: CGFloat = 0
    var glideVelX: CGFloat = 0
    var glideVelY: CGFloat = 0
    var movedDuringDrag: Bool = false
    var dragQuoteShown: Bool = false

    // Hover petting & mouse swipe startle sensing
    var lastGlobalMouse: NSPoint = NSEvent.mouseLocation
    var petHoverLastSignX: Int = 0
    var petHoverFlipTimes: [Date] = []
    var lastPettingTime: Date = .distantPast
    var lastStartleTime: Date = .distantPast

    var petSize: CGFloat = 116

    var availableSkins: [SkinEntry] = []
    var currentSkinID: String = "kunkun"
    var activeMenuBarIcon: String = "🐾"
    var activeMenuBarIconImage: NSImage? = nil
    var activeGreeting: String = ""
    var activeTimeGreetings: SkinTimeGreetings? = nil
    var activeAction1Title: String = ""
    var activeAction1TriggerHint: String? = nil
    var activeAction1Quote: String = ""
    var activeAction1Style: String = "normal"
    var activeAction1PingPong: Bool = false
    var activeAction1Weight: Int = 5
    var activeAction2Title: String = ""
    var activeAction2TriggerHint: String? = nil
    var activeAction2Quote: String = ""
    var activeAction2Style: String = "normal"
    var activeAction2PingPong: Bool = false
    var activeAction2Weight: Int = 5
    var activeDragQuotes: [String] = []
    var activeShakeQuotes: [String] = []
    var activeSleepQuote: String = ""
    var activeWakeQuote: String = ""
    var activeAutoSleepSeconds: TimeInterval? = nil
    var activeGreetingActionId: String? = nil
    var activeDoubleClickActionId: String? = nil
    var activeRapidClickActionId: String? = nil
    var activeShakeActionId: String? = nil
    var activeTypingBurstActionId: String? = nil
    var activeCareActionId: String? = nil
    var activeCareIntervalSeconds: TimeInterval = 1800
    var activeEscapeDoneActionId: String? = nil
    var activePetQuotes: [String] = []
    var activeStartleQuotes: [String] = []
    var activePeekQuotes: [String] = []
    var activeSkits: [[SkinSkitStepConfig]] = []
    var activeFloatIdle: Bool = false
    var recentKeyTimes: [Date] = []
    var pendingTypingBurst: Bool = false
    // Daily typing & slack (摸鱼) stats (persisted per calendar day in UserDefaults)
    private var todayStatsDate: String = ""
    private var todayKeyCount: Int = 0
    private var todayPeakWPM: Int = 0
    private var todayMaxCombo: Int = 0
    private var todayActiveSeconds: Double = 0
    private var todaySlackSeconds: Double = 0
    private var wpmKeyTimes: [Date] = []
    private var currentCombo: Int = 0
    private var rageFrameIndex: Int = 0
    private var lastKeyPressTime: Date = .distantPast
    private var lastHumanActivityTime: Date = Date()
    private var lastObservedMousePos: NSPoint = .zero
    private var lastStatsSampleTime: Date = Date()
    private var lastStatsPersistTime: Date = Date()
    var lastDragX: CGFloat = 0
    var lastDragDir: Int = 0
    var dragShakeCount: Int = 0
    var lastCareTriggerTime: Date = Date()

    var quotes: [String] = []
    var escapeQuotes: [String] = []
    var crossScreenQuotes: [String] = []

    let githubRepo = "kimchou825/PawDesk"
    var isCheckingUpdate: Bool = false

    var currentVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)
            ?? (Bundle.main.infoDictionary?["CFBundleVersion"] as? String)
            ?? "1.0"
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        loadDailyStats()
        lastObservedMousePos = NSEvent.mouseLocation
        discoverSkins()
        let savedSkin = UserDefaults.standard.string(forKey: "selectedSkinID") ?? "kunkun"
        loadAssets(skinID: savedSkin)
        setupWindow()
        petView.eyeConfig = availableSkins.first(where: { $0.id == currentSkinID })?.config?.eyes
        setupStatusBar()
        setupKeyboardMonitor()
        startLoop()
        playLaunchGreeting(duration: 3.0)
        // Silent background update check 3 seconds after launch
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
            self?.checkForUpdates(manual: false)
        }
    }

    private func logDebug(_ msg: String) {
        let line = "\(Date()): \(msg)\n"
        if let data = line.data(using: .utf8) {
            let url = URL(fileURLWithPath: "/tmp/kunkun_key.log")
            if FileManager.default.fileExists(atPath: url.path),
               let fh = try? FileHandle(forWritingTo: url) {
                fh.seekToEndOfFile()
                fh.write(data)
                fh.closeFile()
            } else {
                try? data.write(to: url)
            }
        }
    }

    private func setupKeyboardMonitor() {
        let listenOK = CGPreflightListenEventAccess()
        let axOK = AXIsProcessTrusted()
        let screenOK = CGPreflightScreenCaptureAccess()
        logDebug("start: listenOK=\(listenOK), axOK=\(axOK), screenOK=\(screenOK)")

        // Primary: CGEventTap (.listenOnly only needs Input Monitoring; fallback to .defaultTap if Accessibility is granted)
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        let tapCallback: CGEventTapCallBack = { _, type, event, userInfo in
            if type == .keyDown, let userInfo = userInfo {
                let delegate = Unmanaged<AppDelegate>.fromOpaque(userInfo).takeUnretainedValue()
                DispatchQueue.main.async {
                    delegate.onUserKeyPress()
                }
            }
            return Unmanaged.passUnretained(event)
        }
        if let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: tapCallback,
            userInfo: selfPtr
        ) ?? CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: tapCallback,
            userInfo: selfPtr
        ) {
            self.eventTap = tap
            let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            logDebug("CGEventTap created OK")
        } else {
            logDebug("CGEventTap returned nil, using NSEvent fallback")
            self.globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] _ in
                DispatchQueue.main.async {
                    self?.onUserKeyPress()
                }
            }
        }

        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.onUserKeyPress()
            return event
        }
    }

    private func triggerSpringImpulse(sx: CGFloat, sy: CGFloat) {
        springVelX += sx * 12.0
        springVelY += sy * 12.0
    }

    private func frameIndex(count: Int, fps: Double, pingPong: Bool, elapsed: Double? = nil) -> Int {
        guard count > 1 else { return 0 }
        let t = elapsed ?? tick
        if pingPong && count > 2 {
            let cycle = 2 * count - 2
            let step = Int(max(0, t) * fps) % cycle
            return step < count ? step : (cycle - step)
        }
        return Int(max(0, t) * fps) % count
    }

    private func scheduleNextIdleSwitch(multiplier: Double = 1.0) {
        let range = activityLevel.idleWaitRange
        nextIdleWalkSwitch = Date().addingTimeInterval(Double.random(in: range) * multiplier)
    }

    private func setState(_ newState: PetState, springPop: Bool = true) {
        if state != newState {
            let prev = state
            state = newState
            stateStartTick = tick
            if springPop && prev != .typing && newState != .typing {
                triggerSpringImpulse(sx: -0.07, sy: 0.09)
            }
        }
    }

    private func currentDayString(for date: Date = Date()) -> String {
        let fmt = DateFormatter()
        fmt.calendar = Calendar(identifier: .gregorian)
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt.string(from: date)
    }

    private func loadDailyStats() {
        let today = currentDayString()
        let ud = UserDefaults.standard
        if ud.string(forKey: "statsDate") == today {
            todayStatsDate = today
            todayKeyCount = ud.integer(forKey: "statsKeyCount")
            todayPeakWPM = ud.integer(forKey: "statsPeakWPM")
            todayMaxCombo = ud.integer(forKey: "statsMaxCombo")
            todayActiveSeconds = ud.double(forKey: "statsActiveSeconds")
            todaySlackSeconds = ud.double(forKey: "statsSlackSeconds")
        } else {
            resetDailyStats(for: today)
        }
    }

    private func resetDailyStats(for day: String? = nil) {
        todayStatsDate = day ?? currentDayString()
        todayKeyCount = 0
        todayPeakWPM = 0
        todayMaxCombo = 0
        todayActiveSeconds = 0
        todaySlackSeconds = 0
        wpmKeyTimes.removeAll()
        currentCombo = 0
        saveDailyStats()
    }

    private func rolloverDailyStatsIfNeeded(at now: Date) {
        let today = currentDayString(for: now)
        if todayStatsDate != today {
            resetDailyStats(for: today)
        }
    }

    private func saveDailyStats() {
        let ud = UserDefaults.standard
        ud.set(todayStatsDate, forKey: "statsDate")
        ud.set(todayKeyCount, forKey: "statsKeyCount")
        ud.set(todayPeakWPM, forKey: "statsPeakWPM")
        ud.set(todayMaxCombo, forKey: "statsMaxCombo")
        ud.set(todayActiveSeconds, forKey: "statsActiveSeconds")
        ud.set(todaySlackSeconds, forKey: "statsSlackSeconds")
    }

    func applicationWillTerminate(_ notification: Notification) {
        saveDailyStats()
    }

    private func onUserKeyPress() {
        let now = Date()
        let wasSleeping = (state == .sleep)
        let wasPeeking = (state == .peek)
        rolloverDailyStatsIfNeeded(at: now)
        lastActivityTime = now
        lastHumanActivityTime = now
        skitQueue.removeAll()
        wanderTarget = nil
        typingHand = 1 - typingHand

        // Daily keystroke count, sliding-window peak WPM (5 chars = 1 word), and combo
        todayKeyCount += 1
        wpmKeyTimes = wpmKeyTimes.filter { now.timeIntervalSince($0) <= 10.0 }
        wpmKeyTimes.append(now)
        if wpmKeyTimes.count >= 5, let first = wpmKeyTimes.first {
            let span = max(2.0, now.timeIntervalSince(first))
            let wpm = min(300, Int(round((Double(wpmKeyTimes.count) / 5.0) * (60.0 / span))))
            if wpm > todayPeakWPM { todayPeakWPM = wpm }
        }
        if now.timeIntervalSince(lastKeyPressTime) <= 2.5 {
            currentCombo += 1
        } else {
            currentCombo = 1
        }
        lastKeyPressTime = now
        if currentCombo > todayMaxCombo { todayMaxCombo = currentCombo }
        if !rageTypeFrames.isEmpty {
            rageFrameIndex = (rageFrameIndex + 1) % rageTypeFrames.count
        }
        if currentCombo == 100 {
            showBubble("🔥 100 连击！键盘冒火啦！", duration: 2.5)
        }

        setState(.typing, springPop: wasSleeping || wasPeeking || currentCombo == 100)
        triggerSpringImpulse(sx: currentCombo >= 100 ? 0.055 : 0.032, sy: currentCombo >= 100 ? -0.055 : -0.032)
        typingEndTime = now.addingTimeInterval(currentCombo >= 100 ? 1.0 : 0.7)
        actionEndTime = nil

        // Track typing burst (30+ keystrokes within 8 seconds) for Easter-egg trigger
        if activeTypingBurstActionId != nil {
            recentKeyTimes = recentKeyTimes.filter { now.timeIntervalSince($0) < 8.0 }
            recentKeyTimes.append(now)
            if recentKeyTimes.count >= 30 {
                pendingTypingBurst = true
                recentKeyTimes.removeAll()
            }
        }
        if wasSleeping && !activeWakeQuote.isEmpty {
            showBubble(activeWakeQuote, duration: 1.8)
        }
    }

    private var userSkinsDirectory: String {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.path ?? NSHomeDirectory()
        return appSupport + "/PawDesk/skins"
    }

    private func discoverSkins() {
        let fm = FileManager.default
        let execDir = (Bundle.main.bundlePath as NSString)
        let bundleRes = Bundle.main.resourcePath ?? ""
        let roots = [
            bundleRes + "/assets/skins",
            (execDir.deletingLastPathComponent) + "/assets/skins",
            "/Users/bytedance/.gemini/antigravity/scratch/kunkun-pet/assets/skins",
            userSkinsDirectory
        ]
        var found: [String: SkinEntry] = [:]
        for root in roots {
            guard let items = try? fm.contentsOfDirectory(atPath: root) else { continue }
            for item in items.sorted() {
                let skinPath = root + "/" + item
                if fm.fileExists(atPath: skinPath + "/idle_0.png") {
                    var cfg: SkinConfig? = nil
                    if let data = fm.contents(atPath: skinPath + "/skin.json") {
                        cfg = try? JSONDecoder().decode(SkinConfig.self, from: data)
                    }
                    let displayName = cfg?.name ?? item
                    found[item] = SkinEntry(id: item, name: displayName, path: skinPath, config: cfg)
                }
            }
        }
        availableSkins = found.values.sorted {
            if $0.id == "kunkun" { return true }
            if $1.id == "kunkun" { return false }
            return $0.name < $1.name
        }
    }

    private func loadAssets(skinID: String? = nil) {
        let fm = FileManager.default
        var selectedDir: String? = nil
        var activeSkin: SkinEntry? = nil

        if let sid = skinID, let entry = availableSkins.first(where: { $0.id == sid }) {
            selectedDir = entry.path
            activeSkin = entry
            currentSkinID = entry.id
        } else if let first = availableSkins.first {
            selectedDir = first.path
            activeSkin = first
            currentSkinID = first.id
        }

        if selectedDir == nil {
            let execDir = (Bundle.main.bundlePath as NSString)
            let bundleRes = Bundle.main.resourcePath ?? ""
            let candidates = [
                bundleRes + "/assets",
                (execDir.deletingLastPathComponent) + "/assets",
                "/Users/bytedance/.gemini/antigravity/scratch/kunkun-pet/assets"
            ]
            selectedDir = candidates.first(where: { fm.fileExists(atPath: $0 + "/idle_0.png") }) ?? candidates.last!
        }

        let assetsDir = selectedDir!
        func loadSeq(_ prefix: String, count: Int) -> [NSImage] {
            var arr: [NSImage] = []
            for i in 0..<count {
                if let im = NSImage(contentsOfFile: "\(assetsDir)/\(prefix)_\(i).png") {
                    arr.append(im)
                }
            }
            return arr
        }
        idleFrames = loadSeq("idle", count: 2)
        idleEyesImg = NSImage(contentsOfFile: "\(assetsDir)/idle_0_eyes.png")
        typeFrames = loadSeq("type", count: 2)
        rageTypeFrames = loadSeq(activeSkin?.config?.rageTypePrefix ?? "rage_type", count: 4)
        // Side-walk artwork faces left. Normalize it to the renderer's right-facing baseline.
        walkFrames = loadSeq("walk", count: 4).map { image in
            NSImage(size: image.size, flipped: false) { rect in
                NSGraphicsContext.saveGraphicsState()
                defer { NSGraphicsContext.restoreGraphicsState() }
                let mirror = NSAffineTransform()
                mirror.translateX(by: rect.minX + rect.maxX, yBy: 0)
                mirror.scaleX(by: -1, yBy: 1)
                mirror.concat()
                image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1)
                return true
            }
        }
        moveUpFrames = loadSeq("move_up", count: 4)
        moveDownFrames = loadSeq("move_down", count: 4)

        // Strictly load skin-specific special actions only from this skin's folder (never leak from another skin)
        let cfg = activeSkin?.config
        reminderConfig = cfg?.reminders
        reminderFrames = reminderConfig.map { loadSeq($0.prefix, count: 4) } ?? []
        focusReminderFrames = reminderConfig?.focusPrefix.map { loadSeq($0, count: 4) } ?? []
        let a1Prefix = cfg?.action1Prefix ?? "bball"
        let a2Prefix = cfg?.action2Prefix ?? "dance"
        var a1 = loadSeq(a1Prefix, count: 4)
        if a1.isEmpty && a1Prefix != "action1" { a1 = loadSeq("action1", count: 4) }
        var a2 = loadSeq(a2Prefix, count: 4)
        if a2.isEmpty && a2Prefix != "action2" { a2 = loadSeq("action2", count: 4) }
        basketballFrames = a1
        danceFrames = a2

        // Load optional extended skin capabilities (extraActions, drag, sleep, floating idle)
        extraActions = []
        if let extras = cfg?.extraActions {
            for ext in extras {
                let count = max(1, ext.frameCount ?? 4)
                let frames = loadSeq(ext.prefix, count: count)
                if !frames.isEmpty {
                    extraActions.append(LoadedExtraAction(
                        id: ext.id ?? ext.prefix,
                        title: ext.title,
                        triggerHint: ext.triggerHint,
                        frames: frames,
                        fps: ext.fps ?? 4.8,
                        duration: ext.duration ?? 4.0,
                        quotes: ext.quotes ?? [],
                        style: ext.style ?? "normal",
                        pingPong: ext.pingPong ?? false,
                        randomWeight: max(0, ext.randomWeight ?? 1)
                    ))
                }
            }
        }
        dragFrames = (cfg?.dragPrefix).map { loadSeq($0, count: 4) } ?? []
        sleepFrames = (cfg?.sleepPrefix).map { loadSeq($0, count: 4) } ?? []

        // Reset all skin-specific strings & status icon cleanly before applying this skin's config
        activeMenuBarIcon = cfg?.menuBarIcon ?? "🐾"
        activeMenuBarIconImage = nil
        if let iconFile = cfg?.menuBarIconImage,
           let iconImg = NSImage(contentsOfFile: "\(assetsDir)/\(iconFile)") {
            iconImg.size = NSSize(width: 18, height: 18)
            iconImg.isTemplate = false
            activeMenuBarIconImage = iconImg
        }
        activeGreeting = cfg?.greeting ?? ""
        activeTimeGreetings = cfg?.timeGreetings
        activeAction1Title = cfg?.action1Title ?? (basketballFrames.isEmpty ? "" : "✨ 专属动作 1")
        activeAction1TriggerHint = cfg?.action1TriggerHint
        activeAction1Quote = cfg?.action1Quote ?? ""
        activeAction1Style = cfg?.action1Style ?? "normal"
        activeAction1PingPong = cfg?.action1PingPong ?? false
        activeAction1Weight = max(0, cfg?.action1RandomWeight ?? 5)
        activeAction2Title = cfg?.action2Title ?? (danceFrames.isEmpty ? "" : "✨ 专属动作 2")
        activeAction2TriggerHint = cfg?.action2TriggerHint
        activeAction2Quote = cfg?.action2Quote ?? ""
        activeAction2Style = cfg?.action2Style ?? "normal"
        activeAction2PingPong = cfg?.action2PingPong ?? false
        activeAction2Weight = max(0, cfg?.action2RandomWeight ?? 5)
        activeDragQuotes = cfg?.dragQuotes ?? []
        activeShakeQuotes = cfg?.shakeQuotes ?? []
        activeSleepQuote = cfg?.sleepQuote ?? ""
        activeWakeQuote = cfg?.wakeQuote ?? ""
        activeAutoSleepSeconds = cfg?.autoSleepSeconds
        activeGreetingActionId = cfg?.greetingActionId
        activeDoubleClickActionId = cfg?.doubleClickActionId
        activeRapidClickActionId = cfg?.rapidClickActionId
        activeShakeActionId = cfg?.shakeActionId
        activeTypingBurstActionId = cfg?.typingBurstActionId
        activeCareActionId = cfg?.careActionId
        activeCareIntervalSeconds = max(60, (cfg?.careIntervalMinutes ?? 30.0) * 60.0)
        activeEscapeDoneActionId = cfg?.escapeDoneActionId
        activePetQuotes = cfg?.petQuotes ?? []
        activeStartleQuotes = cfg?.startleQuotes ?? []
        activePeekQuotes = cfg?.peekQuotes ?? []
        activeSkits = cfg?.skits ?? []
        activeFloatIdle = cfg?.floatIdle ?? false
        quotes = cfg?.quotes ?? []
        escapeQuotes = cfg?.escapeQuotes ?? []
        crossScreenQuotes = cfg?.crossScreenQuotes ?? []
        lastActivityTime = Date()
        lastCareTriggerTime = Date()
        recentClickTimes.removeAll()
        recentKeyTimes.removeAll()
        skitQueue.removeAll()
        wanderTarget = nil
        peekEndTime = nil
        pendingTypingBurst = false

        // If currently playing a special action that the new skin doesn't have, reset to idle
        switch state {
        case .basketball where basketballFrames.isEmpty,
             .dance where danceFrames.isEmpty,
             .sleep where sleepFrames.isEmpty,
             .extraAction,
             .peek:
            setState(.idle, springPop: false)
            actionEndTime = nil
        default:
            break
        }

        updateStatusBarIcon()
        if petView != nil {
            petView.clearWarpCache()
            mirrorPetView?.clearWarpCache()
            petView.eyeConfig = cfg?.eyes
            petView.topBendX = 0
            petView.topStretchY = 0
            petView.currentImage = idleEyesImg ?? idleFrames.first
            petView.needsDisplay = true
        }
    }

    private func updateStatusBarIcon() {
        guard statusItem != nil else { return }
        if let img = activeMenuBarIconImage {
            statusItem.button?.image = img
            statusItem.button?.title = ""
        } else {
            statusItem.button?.image = nil
            statusItem.button?.title = activeMenuBarIcon
        }
    }

    private func setupWindow() {
        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let winW = max(petSize, 204)
        let winRect = NSRect(
            x: screenFrame.midX - winW / 2,
            y: screenFrame.minY + 10,
            width: winW,
            height: petSize + 44
        )
        window = PetWindow(
            contentRect: winRect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .statusBar
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.ignoresMouseEvents = false

        petView = PetView(frame: NSRect(origin: .zero, size: winRect.size))
        petView.currentImage = idleFrames.first
        window.contentView = petView
        window.makeKeyAndOrderFront(nil)

        // Seamless cross-screen mirror window: renders the clipped half on the adjacent monitor
        mirrorWindow = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 10, height: 10),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        mirrorWindow.isOpaque = false
        mirrorWindow.backgroundColor = .clear
        mirrorWindow.hasShadow = false
        mirrorWindow.level = .statusBar
        mirrorWindow.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        mirrorWindow.ignoresMouseEvents = true
        mirrorWindow.hidesOnDeactivate = false
        mirrorPetView = PetView(frame: NSRect(origin: .zero, size: NSSize(width: 10, height: 10)))
        mirrorWindow.contentView = mirrorPetView
        mirrorWindow.orderOut(nil)
        applyScreenSharePrivacy()
        applyFullscreenBehavior()

        let wsNC = NSWorkspace.shared.notificationCenter
        wsNC.addObserver(self, selector: #selector(onWorkspaceSpaceOrAppChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        wsNC.addObserver(self, selector: #selector(onWorkspaceSpaceOrAppChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil)

        NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp, .rightMouseDown]) { [weak self] event in
            guard let self = self, event.window == self.window else { return event }
            switch event.type {
            case .leftMouseDown:
                self.lastActivityTime = Date()
                self.skitQueue.removeAll()
                self.wanderTarget = nil
                self.peekEndTime = nil
                self.glideVelX = 0
                self.glideVelY = 0
                self.isDragging = true
                self.movedDuringDrag = false
                self.dragQuoteShown = false
                let loc = NSEvent.mouseLocation
                self.dragStartMouse = loc
                self.lastDragMouse = loc
                self.dragStartOrigin = self.window.frame.origin
                self.lastDragX = loc.x
                self.lastDragDir = 0
                self.dragShakeCount = 0
                self.dragVelX = 0
                self.dragVelY = 0
                if self.state == .peek { self.setState(.idle) }
                self.triggerSpringImpulse(sx: 0.08, sy: -0.08)
            case .leftMouseDragged:
                if self.isDragging {
                    let cur = NSEvent.mouseLocation
                    let vx = cur.x - self.lastDragMouse.x
                    let vy = cur.y - self.lastDragMouse.y
                    self.lastDragMouse = cur
                    self.dragVelX = self.dragVelX * 0.55 + vx * 0.45
                    self.dragVelY = self.dragVelY * 0.55 + vy * 0.45
                    let dx = cur.x - self.dragStartMouse.x
                    let dy = cur.y - self.dragStartMouse.y
                    if hypot(dx, dy) > 4 {
                        self.movedDuringDrag = true
                        if !self.dragQuoteShown, let dq = self.activeDragQuotes.randomElement(), !dq.isEmpty {
                            self.dragQuoteShown = true
                            self.showBubble(dq, duration: 2.2)
                        }
                    }
                    let stepX = cur.x - self.lastDragX
                    if abs(stepX) > 18 {
                        let dir = stepX > 0 ? 1 : -1
                        if self.lastDragDir != 0 && dir != self.lastDragDir {
                            self.dragShakeCount += 1
                        }
                        self.lastDragDir = dir
                        self.lastDragX = cur.x
                    }
                    self.window.setFrameOrigin(NSPoint(x: self.dragStartOrigin.x + dx, y: self.dragStartOrigin.y + dy))
                    self.syncCrossScreenMirror()
                }
            case .leftMouseUp:
                if self.isDragging {
                    self.isDragging = false
                    self.lastActivityTime = Date()
                    if !self.movedDuringDrag {
                        self.handleLeftClick()
                    } else {
                        self.glideVelX = max(-15, min(15, self.dragVelX * 0.50))
                        self.glideVelY = max(-15, min(15, self.dragVelY * 0.50))
                        self.triggerSpringImpulse(sx: 0.14, sy: -0.14)
                        if self.dragShakeCount >= 3, self.triggerActionById(self.activeShakeActionId, showQuote: self.activeShakeQuotes.isEmpty) {
                            self.dragShakeCount = 0
                            if let sq = self.activeShakeQuotes.randomElement(), !sq.isEmpty {
                                self.showBubble(sq, duration: 2.4)
                            }
                        } else if self.avoidText {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) { [weak self] in
                                self?.checkUnderSelfAndEscapeAsync()
                            }
                        }
                    }
                }
            case .rightMouseDown:
                self.lastActivityTime = Date()
                self.showContextMenu(with: event)
            default:
                break
            }
            return nil
        }
    }

    private func setupStatusBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        updateStatusBarIcon()
        statusItem.menu = buildMenu()
    }

    private func menuItem(_ title: String, symbol: String, action: Selector? = nil, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        let configuration = NSImage.SymbolConfiguration(pointSize: 13, weight: .regular)
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration)
        return item
    }

    private func buildMenu(includeEasterEggs: Bool = true) -> NSMenu {
        let menu = NSMenu()
        // Easter-egg actions live ONLY in a collapsed submenu in the macOS menu bar (kept out of right-click menu!)
        if includeEasterEggs {
            let eggMenu = NSMenu()
            if !basketballFrames.isEmpty && !activeAction1Title.isEmpty {
                eggMenu.addItem(withTitle: activeAction1Title, action: #selector(doBasketball), keyEquivalent: "")
            }
            if !danceFrames.isEmpty && !activeAction2Title.isEmpty {
                eggMenu.addItem(withTitle: activeAction2Title, action: #selector(doDance), keyEquivalent: "")
            }
            for (idx, extra) in extraActions.enumerated() {
                let item = NSMenuItem(title: extra.title, action: #selector(doExtraAction(_:)), keyEquivalent: "")
                item.tag = idx
                eggMenu.addItem(item)
            }
            if !sleepFrames.isEmpty {
                eggMenu.addItem(withTitle: "💤 摸鱼打盹", action: #selector(doSleep), keyEquivalent: "")
            }
            if !activeSkits.isEmpty {
                eggMenu.addItem(NSMenuItem.separator())
                eggMenu.addItem(withTitle: "🎬 随机小剧场", action: #selector(doRandomSkit), keyEquivalent: "")
            }
            eggMenu.addItem(withTitle: "👀 贴边暗中观察", action: #selector(doEdgePeek), keyEquivalent: "")
            if !eggMenu.items.isEmpty {
                let eggItem = menuItem("彩蛋动作", symbol: "gift")
                eggItem.submenu = eggMenu
                menu.addItem(eggItem)
                menu.addItem(NSMenuItem.separator())
            }
        }

        let reminderMenu = NSMenu()
        reminderMenu.delegate = self
        populateReminderMenu(reminderMenu)
        let reminderItem = menuItem("计时提醒", symbol: "timer")
        reminderItem.submenu = reminderMenu
        menu.addItem(reminderItem)

        let prefsMenu = NSMenu()
        let walkItem = menuItem(autoWalk ? "自动溜达" : "自动溜达（原地待机）", symbol: "figure.walk", action: #selector(toggleAutoWalk))
        walkItem.state = autoWalk ? .on : .off
        prefsMenu.addItem(walkItem)

        let levelMenu = NSMenu()
        for level in ActivityLevel.allCases {
            let item = NSMenuItem(title: level.title, action: #selector(selectActivityLevel(_:)), keyEquivalent: "")
            item.representedObject = level.rawValue
            item.state = (level == activityLevel) ? .on : .off
            levelMenu.addItem(item)
        }
        let levelItem = menuItem("性格活跃度（\(activityLevel.title)）", symbol: "sparkles")
        levelItem.submenu = levelMenu
        prefsMenu.addItem(levelItem)

        let avoidItem = menuItem("智能避让文字", symbol: "eye", action: #selector(toggleAvoidText))
        avoidItem.state = avoidText ? .on : .off
        prefsMenu.addItem(avoidItem)

        let followItem = menuItem("自动跨屏跟随", symbol: "display", action: #selector(toggleFollowMouseScreen))
        followItem.state = followMouseScreen ? .on : .off
        prefsMenu.addItem(followItem)

        let shareItem = menuItem("投屏共享隐身", symbol: "rectangle.on.rectangle.slash", action: #selector(toggleHideInScreenShare))
        shareItem.state = hideInScreenShare ? .on : .off
        prefsMenu.addItem(shareItem)

        let fsItem = menuItem("全屏时自动隐藏", symbol: "arrow.up.left.and.arrow.down.right", action: #selector(toggleHideInFullscreen))
        fsItem.state = hideInFullscreen ? .on : .off
        prefsMenu.addItem(fsItem)

        let prefsRoot = menuItem("偏好设置", symbol: "gearshape")
        prefsRoot.submenu = prefsMenu
        menu.addItem(prefsRoot)

        menu.addItem(menuItem("今日战绩", symbol: "chart.bar", action: #selector(showDailyStats)))

        if eventTap == nil {
            menu.addItem(menuItem("未获键盘权限（点此去「输入监控」授权）", symbol: "exclamationmark.triangle", action: #selector(openInputMonitoringSettings)))
        }
        menu.addItem(NSMenuItem.separator())

        let skinMenu = NSMenu()
        for skin in availableSkins {
            let item = NSMenuItem(title: skin.name, action: #selector(selectSkin(_:)), keyEquivalent: "")
            item.representedObject = skin.id
            item.state = (skin.id == currentSkinID) ? .on : .off
            skinMenu.addItem(item)
        }
        skinMenu.addItem(NSMenuItem.separator())
        skinMenu.addItem(withTitle: "🔄 重新扫描皮肤", action: #selector(rescanSkins), keyEquivalent: "")
        let skinItem = menuItem("切换皮肤", symbol: "paintpalette")
        skinItem.submenu = skinMenu
        menu.addItem(skinItem)

        let sizeMenu = NSMenu()
        sizeMenu.addItem(withTitle: "小号 (92px)", action: #selector(setSizeSmall), keyEquivalent: "")
        sizeMenu.addItem(withTitle: "中号 (116px)", action: #selector(setSizeMedium), keyEquivalent: "")
        sizeMenu.addItem(withTitle: "大号 (160px)", action: #selector(setSizeLarge), keyEquivalent: "")
        let sizeItem = menuItem("调整大小", symbol: "ruler")
        sizeItem.submenu = sizeMenu
        menu.addItem(sizeItem)

        menu.addItem(menuItem("检查更新 (当前 v\(currentVersion))", symbol: "arrow.clockwise", action: #selector(checkUpdatesManual)))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(menuItem("退出桌宠", symbol: "xmark.circle", action: #selector(quitApp), key: "q"))
        return menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        populateReminderMenu(menu)
    }

    private func populateReminderMenu(_ menu: NSMenu) {
        menu.removeAllItems()
        let now = Date()
        for kind in ReminderKind.allCases {
            if let deadline = reminderDeadlines[kind] {
                let remaining = max(0, Int(ceil(deadline.timeIntervalSince(now))))
                let clock = String(format: "%02d:%02d", remaining / 60, remaining % 60)
                let suffix = kind.isRepeating ? "（定期）" : ""
                let status = menuItem("\(kind.name)剩余 \(clock)\(suffix)", symbol: kind.symbol)
                status.isEnabled = false
                menu.addItem(status)
                let cancel = menuItem("取消\(kind.name)提醒", symbol: "xmark.circle", action: #selector(cancelReminder(_:)))
                cancel.target = self
                cancel.tag = kind.rawValue
                menu.addItem(cancel)
            } else {
                let title = kind.isRepeating
                    ? "\(kind.name) · 每 \(kind.configuredMinutes) 分钟"
                    : "\(kind.name) · \(kind.configuredMinutes) 分钟"
                let start = menuItem(title, symbol: kind.symbol, action: #selector(startReminder(_:)))
                start.target = self
                start.tag = kind.rawValue
                menu.addItem(start)
            }
            if kind == .focus { menu.addItem(.separator()) }
        }
        menu.addItem(.separator())
        let settings = menuItem("设置时长与循环…", symbol: "slider.horizontal.3", action: #selector(configureReminderDurations))
        settings.target = self
        menu.addItem(settings)
    }

    @objc private func configureReminderDurations() {
        let alert = NSAlert()
        alert.messageText = "设置提醒时长与循环"
        alert.informativeText = "勾选「定期重复」后，到点会自动进入下一轮计时。"
        alert.addButton(withTitle: "保存")
        alert.addButton(withTitle: "取消")

        let kinds = ReminderKind.allCases
        let choices = kinds.map { kind in
            let popup = NSPopUpButton()
            for minutes in ReminderKind.minuteOptions {
                popup.addItem(withTitle: "\(minutes) 分钟")
                popup.lastItem?.tag = minutes
            }
            popup.selectItem(withTag: kind.configuredMinutes)
            return popup
        }
        let repeatChecks = kinds.map { kind in
            let checkbox = NSButton(checkboxWithTitle: "定期重复", target: nil, action: nil)
            checkbox.state = kind.isRepeating ? .on : .off
            return checkbox
        }
        let rows: [[NSView]] = kinds.indices.map { idx in
            [NSTextField(labelWithString: kinds[idx].name), choices[idx], repeatChecks[idx]]
        }
        let fields = NSGridView(views: rows)
        fields.columnSpacing = 14
        fields.rowSpacing = 8
        fields.setFrameSize(fields.fittingSize)
        alert.accessoryView = fields

        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        for idx in kinds.indices {
            let kind = kinds[idx]
            if let minutes = choices[idx].selectedItem?.tag {
                UserDefaults.standard.set(minutes, forKey: kind.durationKey)
            }
            UserDefaults.standard.set(repeatChecks[idx].state == .on, forKey: kind.repeatKey)
        }
    }

    @objc private func startReminder(_ sender: NSMenuItem) {
        guard let kind = ReminderKind(rawValue: sender.tag), reminderDeadlines[kind] == nil else { return }
        let minutes = kind.configuredMinutes
        reminderDeadlines[kind] = Date().addingTimeInterval(TimeInterval(minutes * 60))
        if kind.isRepeating {
            showBubble(kind == .focus ? "每 \(minutes) 分钟定期专注开始！" : "每 \(minutes) 分钟定期提醒你喝水！", duration: 2.2)
        } else {
            showBubble(kind == .focus ? "\(minutes) 分钟专注开始！" : "\(minutes) 分钟后提醒你喝水。", duration: 2)
        }
    }

    @objc private func cancelReminder(_ sender: NSMenuItem) {
        guard let kind = ReminderKind(rawValue: sender.tag),
              reminderDeadlines.removeValue(forKey: kind) != nil else { return }
        showBubble(kind == .focus ? "专注计时已取消。" : "喝水提醒已取消。", duration: 2)
    }

    private func reminderFrames(for kind: ReminderKind) -> [NSImage] {
        if kind == .focus && !focusReminderFrames.isEmpty {
            return focusReminderFrames
        }
        return reminderFrames.isEmpty ? idleFrames : reminderFrames
    }

    private func showReminderBanner(kind: ReminderKind, quote: String) {
        dismissReminderBanner()
        reminderOverlayKind = kind

        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? window.screen ?? NSScreen.main
        let sf = screen?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        let panel = NSPanel(
            contentRect: sf,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.sharingType = hideInScreenShare ? .none : .readOnly
        panel.alphaValue = 0

        let frames = reminderFrames(for: kind)
        let overlay = ReminderOverlayView(frame: NSRect(origin: .zero, size: sf.size), isWater: kind == .water, frames: frames)

        // Title & quote card positioned cleanly below the centered hero pet
        let cardW: CGFloat = 420
        let cardH: CGFloat = 136
        let cardX = (sf.width - cardW) / 2
        let cardY = max(48, sf.height * 0.46 - min(340, min(sf.width, sf.height) * 0.44) * 0.32 - cardH - 18)

        let card = NSVisualEffectView(frame: NSRect(x: cardX, y: cardY, width: cardW, height: cardH))
        card.material = .hudWindow
        card.blendingMode = .withinWindow
        card.state = .active
        card.wantsLayer = true
        card.layer?.cornerRadius = 20
        card.layer?.masksToBounds = true
        card.layer?.borderWidth = 1.2
        card.layer?.borderColor = NSColor(calibratedWhite: 1.0, alpha: 0.28).cgColor

        let titleLabel = NSTextField(labelWithString: kind == .water ? "💧 该喝水啦！" : "⏱️ 专注时间到！")
        titleLabel.alignment = .center
        titleLabel.font = NSFont.systemFont(ofSize: 22, weight: .bold)
        titleLabel.textColor = .white
        titleLabel.frame = NSRect(x: 16, y: 88, width: cardW - 32, height: 30)
        card.addSubview(titleLabel)

        let quoteLabel = NSTextField(labelWithString: quote)
        quoteLabel.alignment = .center
        quoteLabel.font = NSFont.systemFont(ofSize: 14.5, weight: .medium)
        quoteLabel.textColor = NSColor(calibratedWhite: 1.0, alpha: 0.88)
        quoteLabel.lineBreakMode = .byTruncatingTail
        quoteLabel.frame = NSRect(x: 18, y: 60, width: cardW - 36, height: 22)
        card.addSubview(quoteLabel)

        let okTitle = kind == .water ? "喝好了 ✓" : "知道了 ✓"
        let okBtn = NSButton(title: okTitle, target: self, action: #selector(dismissReminderBanner))
        okBtn.bezelStyle = .rounded
        okBtn.controlSize = .large
        okBtn.keyEquivalent = "\r"
        okBtn.font = NSFont.systemFont(ofSize: 13.5, weight: .semibold)
        okBtn.frame = NSRect(x: cardW / 2 + 8, y: 14, width: 136, height: 36)
        card.addSubview(okBtn)

        let snoozeBtn = NSButton(title: "5 分钟后再提醒", target: self, action: #selector(snoozeReminderOverlay))
        snoozeBtn.bezelStyle = .rounded
        snoozeBtn.controlSize = .large
        snoozeBtn.font = NSFont.systemFont(ofSize: 13, weight: .medium)
        snoozeBtn.frame = NSRect(x: cardW / 2 - 144, y: 14, width: 136, height: 36)
        card.addSubview(snoozeBtn)

        overlay.addSubview(card)
        panel.contentView = overlay
        panel.orderFrontRegardless()
        reminderBannerPanel = panel

        NSSound(named: NSSound.Name("Glass"))?.play()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.28
            panel.animator().alphaValue = 1.0
        }

        // 30fps smooth animation loop for waves, bubbles & hero frames
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak overlay] _ in
            overlay?.needsDisplay = true
        }
        RunLoop.main.add(timer, forMode: .common)
        reminderOverlayTimer = timer
    }

    @objc private func snoozeReminderOverlay() {
        let kind = reminderOverlayKind ?? .water
        reminderDeadlines[kind] = Date().addingTimeInterval(5 * 60)
        dismissReminderBanner()
        showBubble("好哒，5 分钟后再提醒你！", duration: 2.2)
    }

    @objc private func dismissReminderBanner() {
        reminderOverlayTimer?.invalidate()
        reminderOverlayTimer = nil
        reminderOverlayKind = nil
        if let panel = reminderBannerPanel {
            reminderBannerPanel = nil
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.22
                panel.animator().alphaValue = 0
            }, completionHandler: {
                panel.orderOut(nil)
            })
        }
    }

    private func renderReminder(at now: Date) -> Bool {
        if let current = presentedReminder, now.timeIntervalSince(current.start) >= reminderDisplayDuration {
            presentedReminder = nil
            petView.reminderText = nil
        }
        if presentedReminder == nil && !isDragging && !isHiddenForFullscreen,
           let due = ReminderKind.allCases.compactMap({ kind in
               reminderDeadlines[kind].map { (kind: kind, deadline: $0) }
           }).filter({ $0.deadline <= now }).min(by: { $0.deadline < $1.deadline }) {
            if due.kind.isRepeating {
                reminderDeadlines[due.kind] = now.addingTimeInterval(TimeInterval(due.kind.configuredMinutes * 60))
            } else {
                reminderDeadlines.removeValue(forKey: due.kind)
            }
            presentedReminder = (due.kind, now)
            let quote = (due.kind == .focus ? reminderConfig?.focusQuote : reminderConfig?.waterQuote)
                ?? due.kind.fallbackQuote
            window.orderFrontRegardless()
            showReminderBanner(kind: due.kind, quote: quote)
        }
        guard let current = presentedReminder else { return false }

        let elapsed = max(0, now.timeIntervalSince(current.start))
        petView.reminderText = (current.kind == .focus ? reminderConfig?.focusQuote : reminderConfig?.waterQuote)
            ?? current.kind.fallbackQuote
        let activeFrames = reminderFrames(for: current.kind)
        if activeFrames.isEmpty {
            petView.currentImage = idleFrames.first
        } else {
            let frame = Int(elapsed * 3.5) % activeFrames.count
            petView.currentImage = activeFrames[frame]
        }
        petView.faceLeft = false
        petView.tiltAngle = 0
        petView.bobOffset = elapsed < 2.5 ? CGFloat(abs(sin(elapsed * .pi * 2.0)) * 12) : 0
        petView.needsDisplay = true
        return true
    }

    private func showContextMenu(with event: NSEvent) {
        statusItem.menu = buildMenu(includeEasterEggs: true)
        NSMenu.popUpContextMenu(buildMenu(includeEasterEggs: false), with: event, for: petView)
    }

    @discardableResult
    private func triggerActionById(_ id: String?, showQuote: Bool = true) -> Bool {
        guard let id = id, !id.isEmpty else { return false }
        if id == "action1", !basketballFrames.isEmpty {
            lastActivityTime = Date()
            setState(.basketball)
            actionEndTime = Date().addingTimeInterval(3.8)
            if showQuote && !activeAction1Quote.isEmpty {
                showBubble(activeAction1Quote, duration: 2.8)
            }
            return true
        }
        if id == "action2", !danceFrames.isEmpty {
            lastActivityTime = Date()
            setState(.dance)
            actionEndTime = Date().addingTimeInterval(3.8)
            if showQuote && !activeAction2Quote.isEmpty {
                showBubble(activeAction2Quote, duration: 2.8)
            }
            return true
        }
        if id == "sleep", !sleepFrames.isEmpty {
            doSleep()
            return true
        }
        if let idx = extraActions.firstIndex(where: { $0.id == id }) {
            triggerExtraAction(at: idx, showActionQuote: showQuote)
            return true
        }
        return false
    }

    @objc func selectActivityLevel(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let lvl = ActivityLevel(rawValue: raw) else { return }
        activityLevel = lvl
        UserDefaults.standard.set(raw, forKey: "activityLevel")
        statusItem.menu = buildMenu(includeEasterEggs: true)
        scheduleNextIdleSwitch(multiplier: 0.6)
        showBubble("已切换为：\(lvl.title)", duration: 2.0)
    }

    @objc func doRandomSkit() {
        guard let skit = activeSkits.randomElement(), !skit.isEmpty else { return }
        startSkit(skit)
    }

    @objc func doEdgePeek() {
        startEdgePeek()
    }

    private func startSkit(_ steps: [SkinSkitStepConfig]) {
        guard !steps.isEmpty else { return }
        skitQueue = steps
        wanderTarget = nil
        peekEndTime = nil
        advanceSkitIfNeeded()
    }

    @discardableResult
    private func advanceSkitIfNeeded() -> Bool {
        guard !skitQueue.isEmpty else { return false }
        let step = skitQueue.removeFirst()
        let dur = step.duration ?? 3.0
        switch step.action {
        case "action1":
            if !basketballFrames.isEmpty {
                setState(.basketball)
                actionEndTime = Date().addingTimeInterval(dur)
                if let q = step.quote, !q.isEmpty { showBubble(q, duration: min(3.0, dur)) }
                else if !activeAction1Quote.isEmpty { showBubble(activeAction1Quote, duration: min(3.0, dur)) }
                return true
            }
        case "action2":
            if !danceFrames.isEmpty {
                setState(.dance)
                actionEndTime = Date().addingTimeInterval(dur)
                if let q = step.quote, !q.isEmpty { showBubble(q, duration: min(3.0, dur)) }
                else if !activeAction2Quote.isEmpty { showBubble(activeAction2Quote, duration: min(3.0, dur)) }
                return true
            }
        case "sleep":
            if !sleepFrames.isEmpty {
                setState(.sleep)
                actionEndTime = step.duration.map { Date().addingTimeInterval($0) }
                if let q = step.quote, !q.isEmpty { showBubble(q, duration: 2.4) }
                else if !activeSleepQuote.isEmpty { showBubble(activeSleepQuote, duration: 2.2) }
                return true
            }
        case "idle":
            setState(.idle)
            actionEndTime = Date().addingTimeInterval(dur)
            if let q = step.quote, !q.isEmpty { showBubble(q, duration: min(2.8, dur)) }
            return true
        default:
            if let idx = extraActions.firstIndex(where: { $0.id == step.action }) {
                triggerExtraAction(at: idx, showActionQuote: true, customDuration: step.duration, customQuote: step.quote)
                return true
            }
        }
        return advanceSkitIfNeeded()
    }

    private func startEdgePeek() {
        guard let screen = (window.screen ?? NSScreen.main) else { return }
        let v = screen.visibleFrame
        let cur = window.frame.origin
        let goRight = (cur.x + window.frame.width / 2) >= v.midX
        peekOnRightEdge = goRight
        let edgeX = goRight ? (v.maxX - window.frame.width + petSize * 0.14) : (v.minX - petSize * 0.14)
        let edgeY = max(v.minY + 30, min(v.maxY - window.frame.height - 60, cur.y + CGFloat.random(in: -55...75)))
        wanderTarget = NSPoint(x: edgeX, y: edgeY)
        wanderStartDist = max(1, hypot(edgeX - cur.x, edgeY - cur.y))
        setState(.walk)
        peekEndTime = Date().addingTimeInterval(Double.random(in: 12.0...22.0))
        nextIdleWalkSwitch = Date().addingTimeInterval(20.0)
    }

    private func startSmoothWander() {
        guard !walkFrames.isEmpty, let screen = (window.screen ?? NSScreen.main) else { return }
        let v = screen.visibleFrame
        let cur = window.frame.origin
        var dx = CGFloat.random(in: 130...340) * (Bool.random() ? 1.0 : -1.0)
        var targetX = cur.x + dx
        if targetX < v.minX + 10 || targetX > v.maxX - window.frame.width - 10 {
            dx = -dx
            targetX = max(v.minX + 10, min(v.maxX - window.frame.width - 10, cur.x + dx))
        }
        var targetY = cur.y
        if activeFloatIdle {
            let dy = CGFloat.random(in: -70...85)
            targetY = max(v.minY + 12, min(v.minY + min(260, v.height * 0.42), cur.y + dy))
        }
        direction = targetX >= cur.x ? 1.0 : -1.0
        wanderTarget = NSPoint(x: targetX, y: targetY)
        wanderStartDist = max(1.0, hypot(targetX - cur.x, targetY - cur.y))
        peekEndTime = nil
        setState(.walk)
        nextIdleWalkSwitch = Date().addingTimeInterval(14.0)
    }

    @objc func doBasketball() {
        lastActivityTime = Date()
        skitQueue.removeAll()
        setState(.basketball)
        actionEndTime = Date().addingTimeInterval(4.0)
        if !activeAction1Quote.isEmpty {
            showBubble(activeAction1Quote, duration: 3.0)
        }
    }

    @objc func doDance() {
        lastActivityTime = Date()
        skitQueue.removeAll()
        setState(.dance)
        actionEndTime = Date().addingTimeInterval(4.0)
        if !activeAction2Quote.isEmpty {
            showBubble(activeAction2Quote, duration: 3.0)
        }
    }

    @objc func doExtraAction(_ sender: NSMenuItem) {
        skitQueue.removeAll()
        triggerExtraAction(at: sender.tag)
    }

    private func triggerExtraAction(at index: Int, showActionQuote: Bool = true, customDuration: TimeInterval? = nil, customQuote: String? = nil) {
        guard index >= 0 && index < extraActions.count else { return }
        let extra = extraActions[index]
        lastActivityTime = Date()
        setState(.extraAction(index))
        if extra.style == "once" {
            stateStartTick = tick
        }
        let dur = customDuration ?? extra.duration
        actionEndTime = Date().addingTimeInterval(dur)
        if let cq = customQuote, !cq.isEmpty {
            showBubble(cq, duration: min(3.2, dur))
        } else if showActionQuote {
            if let q = extra.quotes.randomElement(), !q.isEmpty {
                showBubble(q, duration: min(3.2, dur))
            } else if let q = quotes.randomElement(), !q.isEmpty {
                showBubble(q, duration: 2.8)
            }
        }
    }

    @objc func doSleep() {
        guard !sleepFrames.isEmpty else { return }
        skitQueue.removeAll()
        wanderTarget = nil
        peekEndTime = nil
        setState(.sleep)
        actionEndTime = nil
        if !activeSleepQuote.isEmpty {
            showBubble(activeSleepQuote, duration: 2.2)
        }
    }

    private func resolvedGreeting() -> String {
        if let tg = activeTimeGreetings {
            let hour = Calendar.current.component(.hour, from: Date())
            let candidate: String?
            switch hour {
            case 5..<12: candidate = tg.morning
            case 12..<18: candidate = tg.afternoon
            case 18..<23: candidate = tg.evening
            default: candidate = tg.night
            }
            if let c = candidate, !c.isEmpty { return c }
        }
        return activeGreeting
    }

    private func playLaunchGreeting(duration: TimeInterval) {
        let greet = resolvedGreeting()
        _ = triggerActionById(activeGreetingActionId, showQuote: greet.isEmpty)
        if !greet.isEmpty {
            showBubble(greet, duration: duration)
        }
    }

    @objc func selectSkin(_ sender: NSMenuItem) {
        guard let sid = sender.representedObject as? String else { return }
        loadAssets(skinID: sid)
        UserDefaults.standard.set(sid, forKey: "selectedSkinID")
        statusItem.menu = buildMenu(includeEasterEggs: true)
        playLaunchGreeting(duration: 2.5)
    }

    @objc func openUserSkinsFolder() {
        try? FileManager.default.createDirectory(atPath: userSkinsDirectory, withIntermediateDirectories: true)
        NSWorkspace.shared.open(URL(fileURLWithPath: userSkinsDirectory))
    }

    @objc func rescanSkins() {
        discoverSkins()
        statusItem.menu = buildMenu()
        showBubble("已扫描到 \(availableSkins.count) 套皮肤 🎨", duration: 2.2)
    }

    @objc func toggleAvoidText() {
        avoidText.toggle()
        UserDefaults.standard.set(avoidText, forKey: "avoidTextEnabled")
        if avoidText {
            screenCaptureFailed = false
        }
        if avoidText && !CGPreflightScreenCaptureAccess() {
            CGRequestScreenCaptureAccess()
        }
        statusItem.menu = buildMenu(includeEasterEggs: true)
        showBubble(avoidText ? "已开启文字避让 👀" : "已关闭文字避让", duration: 2.0)
    }

    @objc func showDailyStats() {
        rolloverDailyStatsIfNeeded(at: Date())
        saveDailyStats()

        let activeMin = Int(todayActiveSeconds / 60.0)
        let slackMin = Int(todaySlackSeconds / 60.0)
        let totalSec = max(1.0, todayActiveSeconds + todaySlackSeconds)
        let slackPct = Int(round((todaySlackSeconds / totalSec) * 100.0))

        let badgeTitle: String
        if todayMaxCombo >= 100 || todayKeyCount >= 5000 {
            badgeTitle = "🔥 键盘冒烟战神"
        } else if todayKeyCount >= 1500 {
            badgeTitle = "⚡️ 稳健输出主力"
        } else if slackMin >= 20 && slackPct >= 55 {
            badgeTitle = "🐟 摸鱼艺术大师"
        } else if todayKeyCount > 0 {
            badgeTitle = "✨ 正在进入状态"
        } else {
            badgeTitle = "🌱 今日刚开张"
        }

        let fmt = NumberFormatter()
        fmt.numberStyle = .decimal
        let keysText = (fmt.string(from: NSNumber(value: todayKeyCount)) ?? "\(todayKeyCount)") + " 下"

        let alert = NSAlert()
        alert.messageText = "今日战绩 · \(todayStatsDate)"
        alert.informativeText = "今日称号：\(badgeTitle)"
        alert.alertStyle = .informational
        alert.addButton(withTitle: "好")
        alert.addButton(withTitle: "重置今日数据")

        let rowsData: [(String, String)] = [
            ("⌨️ 今日敲击", keysText),
            ("⚡️ 最高手速", "\(todayPeakWPM) WPM"),
            ("🔥 最长连击", "\(todayMaxCombo) 连击" + (todayMaxCombo >= 100 ? "（已破百）" : "")),
            ("🐟 活跃 / 摸鱼", "\(activeMin) 分钟活跃 · \(slackMin) 分钟摸鱼（摸鱼率 \(slackPct)%）")
        ]
        let gridRows: [[NSView]] = rowsData.map { label, val in
            let k = NSTextField(labelWithString: label)
            k.font = NSFont.systemFont(ofSize: 12.5, weight: .medium)
            k.textColor = .secondaryLabelColor
            let v = NSTextField(labelWithString: val)
            v.font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
            v.textColor = .labelColor
            return [k, v]
        }
        let grid = NSGridView(views: gridRows)
        grid.columnSpacing = 18
        grid.rowSpacing = 8
        grid.setFrameSize(grid.fittingSize)
        alert.accessoryView = grid

        NSApp.activate(ignoringOtherApps: true)
        let resp = alert.runModal()
        if resp == .alertSecondButtonReturn {
            resetDailyStats()
            showBubble("今日战绩已清零，重新出发！", duration: 2.0)
        }
    }

    @objc func toggleFollowMouseScreen() {
        followMouseScreen.toggle()
        statusItem.menu = buildMenu(includeEasterEggs: true)
        showBubble(followMouseScreen ? "已开启自动跨屏跟随 🖥️" : "已关闭自动跨屏跟随", duration: 2.0)
    }

    private func applyScreenSharePrivacy() {
        let sharing: NSWindow.SharingType = hideInScreenShare ? .none : .readOnly
        window?.sharingType = sharing
        mirrorWindow?.sharingType = sharing
        reminderBannerPanel?.sharingType = sharing
    }

    @objc func toggleHideInScreenShare() {
        hideInScreenShare.toggle()
        UserDefaults.standard.set(hideInScreenShare, forKey: "hideInScreenShareEnabled")
        applyScreenSharePrivacy()
        statusItem.menu = buildMenu(includeEasterEggs: true)
        showBubble(hideInScreenShare ? "共享屏幕时对方看不见我啦 🙈" : "已关闭投屏隐身（可录屏）", duration: 2.2)
    }

    private func applyFullscreenBehavior() {
        let behavior: NSWindow.CollectionBehavior = hideInFullscreen
            ? [.canJoinAllSpaces]
            : [.canJoinAllSpaces, .fullScreenAuxiliary]
        window?.collectionBehavior = behavior
        mirrorWindow?.collectionBehavior = behavior
    }

    @objc func toggleHideInFullscreen() {
        hideInFullscreen.toggle()
        UserDefaults.standard.set(hideInFullscreen, forKey: "hideInFullscreenEnabled")
        applyFullscreenBehavior()
        updateFullscreenVisibility(force: true)
        statusItem.menu = buildMenu(includeEasterEggs: true)
        showBubble(hideInFullscreen ? "全屏时我会自动躲起来 🫥" : "已关闭全屏自动隐藏", duration: 2.2)
    }

    @objc private func onWorkspaceSpaceOrAppChanged() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            self?.updateFullscreenVisibility(force: true)
        }
    }

    private func isFullscreenAppActive(on screen: NSScreen) -> Bool {
        let primaryH = NSScreen.screens.first?.frame.height ?? screen.frame.height
        let cgScreen = CGRect(
            x: screen.frame.minX,
            y: primaryH - screen.frame.maxY,
            width: screen.frame.width,
            height: screen.frame.height
        )
        let myPID = ProcessInfo.processInfo.processIdentifier

        // Signal 1: Accessibility AXFullScreen on frontmost app (exact truth when granted)
        if AXIsProcessTrusted(),
           let frontApp = NSWorkspace.shared.frontmostApplication,
           frontApp.processIdentifier != myPID {
            let appEl = AXUIElementCreateApplication(frontApp.processIdentifier)
            var winRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(appEl, kAXFocusedWindowAttribute as CFString, &winRef) == .success,
               let winEl = winRef {
                var fsRef: CFTypeRef?
                if AXUIElementCopyAttributeValue(winEl as! AXUIElement, "AXFullScreen" as CFString, &fsRef) == .success,
                   let isFS = fsRef as? Bool, isFS {
                    var posRef: CFTypeRef?
                    var sizeRef: CFTypeRef?
                    if AXUIElementCopyAttributeValue(winEl as! AXUIElement, kAXPositionAttribute as CFString, &posRef) == .success,
                       AXUIElementCopyAttributeValue(winEl as! AXUIElement, kAXSizeAttribute as CFString, &sizeRef) == .success,
                       let pVal = posRef, let sVal = sizeRef {
                        var pt = CGPoint.zero
                        var sz = CGSize.zero
                        if AXValueGetValue(pVal as! AXValue, .cgPoint, &pt),
                           AXValueGetValue(sVal as! AXValue, .cgSize, &sz) {
                            let axRect = CGRect(origin: pt, size: sz)
                            let inter = axRect.intersection(cgScreen)
                            if !inter.isNull && (inter.width * inter.height) > (cgScreen.width * cgScreen.height * 0.5) {
                                return true
                            }
                        }
                    } else if NSScreen.screens.count == 1 || screen == NSScreen.main {
                        return true
                    }
                }
            }
        }

        // Signal 2: Language-independent CGWindowList check (zero permissions required!)
        guard let winList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return false
        }

        var hasVisibleMenuBar = false
        for w in winList {
            let layer = w[kCGWindowLayer as String] as? Int ?? -1
            let alpha = w[kCGWindowAlpha as String] as? Double ?? 0
            guard (layer == 24 || layer == 25), alpha > 0.01,
                  let bDict = w[kCGWindowBounds as String] as? NSDictionary,
                  let b = CGRect(dictionaryRepresentation: bDict) else { continue }
            if b.width >= cgScreen.width - 10 && b.height >= 20 && b.height <= 64
                && abs(b.minX - cgScreen.minX) <= 4 && abs(b.minY - cgScreen.minY) <= 4 {
                hasVisibleMenuBar = true
                break
            }
        }

        let ignoredBundles: Set<String> = [
            "com.apple.dock",
            "com.apple.finder",
            "com.apple.WindowManager",
            "com.apple.wallpaper.agent",
            "com.apple.controlcenter",
            "com.apple.notificationcenterui",
            "com.apple.Spotlight",
            "com.apple.loginwindow",
            "com.apple.systemuiserver",
            "com.apple.TextInputMenuAgent",
            "com.apple.screencaptureui"
        ]

        for w in winList {
            let pid = w[kCGWindowOwnerPID as String] as? pid_t ?? 0
            if pid == myPID { continue }
            let alpha = w[kCGWindowAlpha as String] as? Double ?? 0
            guard alpha > 0.01 else { continue }
            let layer = w[kCGWindowLayer as String] as? Int ?? -1
            guard layer == 0 || layer >= 26 else { continue }
            let owner = w[kCGWindowOwnerName as String] as? String ?? ""
            if owner == "Window Server" || owner == "MenuBarAgent" { continue }
            if let bid = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier, ignoredBundles.contains(bid) {
                continue
            }
            guard let bDict = w[kCGWindowBounds as String] as? NSDictionary,
                  let b = CGRect(dictionaryRepresentation: bDict) else { continue }

            // Case A: Covers full screen frame including menu bar (video fullscreen, games, Keynote/PPT, non-notch fullscreen)
            if b.width >= cgScreen.width - 4 && b.height >= cgScreen.height - 4
                && abs(b.minX - cgScreen.minX) <= 4 && abs(b.minY - cgScreen.minY) <= 4 {
                return true
            }
            // Case B: Notched MacBook native Full-Screen Space (fills below notch to very bottom & menu bar hidden)
            if !hasVisibleMenuBar && b.width >= cgScreen.width - 4
                && abs(b.minX - cgScreen.minX) <= 4
                && b.minY <= cgScreen.minY + 56
                && b.maxY >= cgScreen.maxY - 4 {
                return true
            }
        }
        return false
    }

    private func updateFullscreenVisibility(force: Bool) {
        guard window != nil, !isDragging else { return }
        if !hideInFullscreen {
            if isHiddenForFullscreen {
                isHiddenForFullscreen = false
                window.orderFrontRegardless()
                syncCrossScreenMirror()
            }
            return
        }
        let now = Date()
        if !force && now.timeIntervalSince(lastFullscreenCheckTime) < 0.4 { return }
        lastFullscreenCheckTime = now

        let screen = window.screen ?? NSScreen.main ?? NSScreen.screens.first
        let shouldHide = screen.map { isFullscreenAppActive(on: $0) } ?? false
        if shouldHide && !isHiddenForFullscreen {
            isHiddenForFullscreen = true
            window.orderOut(nil)
            mirrorWindow?.orderOut(nil)
        } else if !shouldHide && isHiddenForFullscreen {
            isHiddenForFullscreen = false
            window.orderFrontRegardless()
            syncCrossScreenMirror()
        }
    }

    private func startWalking(to target: NSPoint, on targetScreen: NSScreen?) {
        let curScreen = window.screen ?? NSScreen.main
        var points: [NSPoint] = []

        if let cur = curScreen, let tgt = targetScreen, cur != tgt {
            let cf = cur.frame
            let tf = tgt.frame
            let winW = window.frame.width
            let winH = window.frame.height

            // Check horizontal adjacency (side-by-side monitors)
            let overlapMinY = max(cur.visibleFrame.minY, tgt.visibleFrame.minY)
            let overlapMaxY = min(cur.visibleFrame.maxY - winH, tgt.visibleFrame.maxY - winH)
            if abs(cf.maxX - tf.minX) <= 20 || abs(tf.maxX - cf.minX) <= 20 {
                let portalY: CGFloat
                if overlapMaxY >= overlapMinY {
                    portalY = max(overlapMinY, min(overlapMaxY, window.frame.origin.y))
                } else {
                    portalY = tgt.visibleFrame.minY + 10
                }
                let goingRight = tf.minX >= cf.maxX - 20
                let curEdgeX = goingRight ? (cf.maxX - winW) : cf.minX
                let tgtEdgeX = goingRight ? tf.minX : (tf.maxX - winW)
                points.append(NSPoint(x: curEdgeX, y: portalY))
                points.append(NSPoint(x: tgtEdgeX, y: portalY))
            } else if abs(cf.maxY - tf.minY) <= 20 || abs(tf.maxY - cf.minY) <= 20 {
                // Vertical adjacency (top/bottom stacked monitors)
                let overlapMinX = max(cur.visibleFrame.minX, tgt.visibleFrame.minX)
                let overlapMaxX = min(cur.visibleFrame.maxX - winW, tgt.visibleFrame.maxX - winW)
                let portalX: CGFloat
                if overlapMaxX >= overlapMinX {
                    portalX = max(overlapMinX, min(overlapMaxX, window.frame.origin.x))
                } else {
                    portalX = tgt.visibleFrame.midX - winW / 2
                }
                let goingUp = tf.minY >= cf.maxY - 20
                let curEdgeY = goingUp ? (cf.maxY - winH) : cf.minY
                let tgtEdgeY = goingUp ? tf.minY : (tf.maxY - winH)
                points.append(NSPoint(x: portalX, y: curEdgeY))
                points.append(NSPoint(x: portalX, y: tgtEdgeY))
            }
        }
        points.append(target)

        walkWaypoints = Array(points.dropFirst())
        escapeTarget = points.first
        isEscapingText = true
        wanderTarget = nil
        peekEndTime = nil
        skitQueue.removeAll()
        setState(.walk)
        actionEndTime = nil
        nextIdleWalkSwitch = Date().addingTimeInterval(25.0)
    }

    @objc func summonToMouseScreen() {
        let mouse = NSEvent.mouseLocation
        let targetScreen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main
        guard let vFrame = targetScreen?.visibleFrame else { return }
        let target = NSPoint(x: vFrame.midX - window.frame.width / 2, y: vFrame.minY + 12)
        startWalking(to: target, on: targetScreen)
        if Double.random(in: 0..<1) < 0.5, let q = crossScreenQuotes.randomElement(), !q.isEmpty {
            showBubble(q, duration: 2.0)
        }
    }

    @objc func openInputMonitoringSettings() {
        CGRequestListenEventAccess()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc func toggleAutoWalk() {
        autoWalk.toggle()
        actionEndTime = nil
        isEscapingText = false
        escapeTarget = nil
        walkWaypoints = []
        wanderTarget = nil
        peekEndTime = nil
        skitQueue.removeAll()
        if autoWalk && !walkFrames.isEmpty {
            startSmoothWander()
        } else {
            setState(.idle)
        }
        statusItem.menu = buildMenu(includeEasterEggs: true)
    }

    @objc func setSizeSmall() { resizePet(to: 92) }
    @objc func setSizeMedium() { resizePet(to: 116) }
    @objc func setSizeLarge() { resizePet(to: 160) }

    private func resizePet(to newSize: CGFloat) {
        petSize = newSize
        var frame = window.frame
        frame.size = NSSize(width: max(petSize, 204), height: petSize + 44)
        window.setFrame(frame, display: true)
        petView.frame = NSRect(origin: .zero, size: frame.size)
    }

    @objc func resetPosition() {
        wanderTarget = nil
        peekEndTime = nil
        glideVelX = 0
        glideVelY = 0
        smoothPeekShift = 0
        if state == .peek { setState(.idle) }
        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        window.setFrameOrigin(NSPoint(x: screenFrame.midX - petSize / 2, y: screenFrame.minY + 10))
    }

    @objc func quitApp() {
        NSApp.terminate(nil)
    }

    @objc func checkUpdatesManual() {
        checkForUpdates(manual: true)
    }

    private func isVersion(_ remote: String, newerThan local: String) -> Bool {
        let rParts = remote.trimmingCharacters(in: CharacterSet(charactersIn: "vV ")).split(separator: ".").compactMap { Int($0) }
        let lParts = local.trimmingCharacters(in: CharacterSet(charactersIn: "vV ")).split(separator: ".").compactMap { Int($0) }
        let count = max(rParts.count, lParts.count)
        for i in 0..<count {
            let r = i < rParts.count ? rParts[i] : 0
            let l = i < lParts.count ? lParts[i] : 0
            if r != l { return r > l }
        }
        return false
    }

    private func extractReleaseNotes(from html: String) -> String {
        // GitHub Release page wraps the release notes body in <div ... class="markdown-body ...">...</div>
        let openPattern = #"<div[^>]*class="[^"]*markdown-body[^"]*"[^>]*>"#
        guard let openRegex = try? NSRegularExpression(pattern: openPattern, options: [.caseInsensitive]),
              let openMatch = openRegex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
              let openRange = Range(openMatch.range, in: html) else {
            return ""
        }
        // Balance nested <div>...</div> tags so inner heading divs don't truncate the release notes
        let tail = html[openRange.upperBound...]
        var depth = 1
        var bodyEnd = tail.endIndex
        if let divRegex = try? NSRegularExpression(pattern: #"</?div\b[^>]*>"#, options: [.caseInsensitive]) {
            let nsTail = String(tail)
            let matches = divRegex.matches(in: nsTail, range: NSRange(nsTail.startIndex..., in: nsTail))
            for m in matches {
                guard let r = Range(m.range, in: nsTail) else { continue }
                let token = nsTail[r].lowercased()
                if token.hasPrefix("</div") {
                    depth -= 1
                    if depth == 0 {
                        bodyEnd = tail.index(tail.startIndex, offsetBy: nsTail.distance(from: nsTail.startIndex, to: r.lowerBound))
                        break
                    }
                } else {
                    depth += 1
                }
            }
        }
        var text = String(tail[..<bodyEnd])
        // Remove anchor icons / SVGs and preserve semantic headings, list items, bold, and inline code
        let preClean: [(String, String)] = [
            (#"<svg[\s\S]*?</svg>"#, ""),
            (#"<a[^>]*class="[^"]*anchor[^"]*"[^>]*>[\s\S]*?</a>"#, ""),
            (#"<(strong|b)\b[^>]*>([\s\S]*?)</\1>"#, "@@B@@$2@@/B@@"),
            (#"<code\b[^>]*>([\s\S]*?)</code>"#, "@@C@@$1@@/C@@")
        ]
        for (pat, rep) in preClean {
            if let r = try? NSRegularExpression(pattern: pat, options: [.caseInsensitive]) {
                text = r.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: rep)
            }
        }
        // Collapse internal newlines inside <h1>..<h6> and <li> so each heading/bullet stays on one marked line
        for (tagPat, marker) in [(#"<h[1-6][^>]*>([\s\S]*?)</h[1-6]>"#, "@@H@@"), (#"<li[^>]*>([\s\S]*?)</li>"#, "@@LI@@")] {
            if let r = try? NSRegularExpression(pattern: tagPat, options: [.caseInsensitive]) {
                let nsText = text as NSString
                let matches = r.matches(in: text, range: NSRange(location: 0, length: nsText.length)).reversed()
                var mutable = text
                for m in matches {
                    guard let fullR = Range(m.range, in: mutable),
                          let innerR = Range(m.range(at: 1), in: mutable) else { continue }
                    let inner = String(mutable[innerR])
                        .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                        .trimmingCharacters(in: .whitespaces)
                    mutable.replaceSubrange(fullR, with: "\n\(marker)\(inner)\n")
                }
                text = mutable
            }
        }
        let postClean: [(String, String)] = [
            (#"</(p|div|tr|blockquote)>"#, "\n"),
            (#"<br\s*/?>"#, "\n"),
            (#"<[^>]+>"#, ""),
            (#"&amp;"#, "&"),
            (#"&lt;"#, "<"),
            (#"&gt;"#, ">"),
            (#"&quot;"#, "\""),
            (#"&#39;"#, "'"),
            (#"&nbsp;"#, " ")
        ]
        for (pat, rep) in postClean {
            if let r = try? NSRegularExpression(pattern: pat, options: [.caseInsensitive]) {
                text = r.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: rep)
            }
        }
        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return lines.joined(separator: "\n")
    }

    private func buildStyledInlineText(
        _ raw: String,
        baseFont: NSFont,
        boldFont: NSFont,
        codeFont: NSFont,
        baseColor: NSColor,
        paragraphStyle: NSParagraphStyle,
        autoBoldLeadIn: Bool
    ) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let baseAttrs: [NSAttributedString.Key: Any] = [
            .font: baseFont,
            .foregroundColor: baseColor,
            .paragraphStyle: paragraphStyle
        ]
        let boldAttrs: [NSAttributedString.Key: Any] = [
            .font: boldFont,
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: paragraphStyle
        ]
        let codeAttrs: [NSAttributedString.Key: Any] = [
            .font: codeFont,
            .foregroundColor: NSColor.labelColor,
            .backgroundColor: NSColor.quaternaryLabelColor,
            .paragraphStyle: paragraphStyle
        ]

        let hasExplicitBold = raw.contains("@@B@@")
        let tokenPattern = #"@@B@@([\s\S]*?)@@/B@@|@@C@@([\s\S]*?)@@/C@@"#
        if let regex = try? NSRegularExpression(pattern: tokenPattern, options: []) {
            let nsRaw = raw as NSString
            let matches = regex.matches(in: raw, range: NSRange(location: 0, length: nsRaw.length))
            var cursor = 0
            for m in matches {
                if m.range.location > cursor {
                    let plain = nsRaw.substring(with: NSRange(location: cursor, length: m.range.location - cursor))
                    result.append(NSAttributedString(string: plain, attributes: baseAttrs))
                }
                if m.range(at: 1).location != NSNotFound {
                    let boldText = nsRaw.substring(with: m.range(at: 1))
                        .replacingOccurrences(of: "@@C@@", with: "")
                        .replacingOccurrences(of: "@@/C@@", with: "")
                    result.append(NSAttributedString(string: boldText, attributes: boldAttrs))
                } else if m.range(at: 2).location != NSNotFound {
                    let codeText = " " + nsRaw.substring(with: m.range(at: 2)) + " "
                    result.append(NSAttributedString(string: codeText, attributes: codeAttrs))
                }
                cursor = m.range.location + m.range.length
            }
            if cursor < nsRaw.length {
                let tail = nsRaw.substring(from: cursor)
                result.append(NSAttributedString(string: tail, attributes: baseAttrs))
            }
        } else {
            let clean = raw
                .replacingOccurrences(of: "@@B@@", with: "")
                .replacingOccurrences(of: "@@/B@@", with: "")
                .replacingOccurrences(of: "@@C@@", with: "")
                .replacingOccurrences(of: "@@/C@@", with: "")
            result.append(NSAttributedString(string: clean, attributes: baseAttrs))
        }

        // If a bullet item has no explicit <strong>, auto-bold a concise "标题：" lead-in
        if autoBoldLeadIn && !hasExplicitBold {
            let str = result.string
            if let colonRange = str.range(of: "：") ?? str.range(of: ": ") {
                let prefixLen = str.distance(from: str.startIndex, to: colonRange.upperBound)
                if prefixLen > 0 && prefixLen <= 16 {
                    let nsRange = NSRange(str.startIndex..<colonRange.upperBound, in: str)
                    result.addAttributes(boldAttrs, range: nsRange)
                }
            }
        }
        return result
    }

    private func makeScrollableNotesView(formatted text: String) -> NSView {
        let width: CGFloat = 420
        let height: CGFloat = 240
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = true
        scroll.backgroundColor = .textBackgroundColor
        scroll.wantsLayer = true
        scroll.layer?.cornerRadius = 10
        scroll.layer?.masksToBounds = true
        scroll.layer?.borderWidth = 1
        scroll.layer?.borderColor = NSColor.separatorColor.cgColor

        let tv = NSTextView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        tv.isEditable = false
        tv.isSelectable = true
        tv.drawsBackground = false
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = false
        tv.autoresizingMask = [.width]
        tv.textContainer?.widthTracksTextView = true
        tv.textContainerInset = NSSize(width: 14, height: 12)

        let bodyFont = NSFont.systemFont(ofSize: 12.5, weight: .regular)
        let boldFont = NSFont.systemFont(ofSize: 12.5, weight: .semibold)
        let headingFont = NSFont.systemFont(ofSize: 13.5, weight: .semibold)
        let codeFont = NSFont.monospacedSystemFont(ofSize: 11.5, weight: .regular)

        let fullAttr = NSMutableAttributedString()
        let lines = text.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }

        for (idx, line) in lines.enumerated() {
            if idx > 0 {
                fullAttr.append(NSAttributedString(string: "\n"))
            }
            if line.hasPrefix("@@H@@") {
                let title = String(line.dropFirst(5))
                    .replacingOccurrences(of: "@@B@@", with: "")
                    .replacingOccurrences(of: "@@/B@@", with: "")
                    .replacingOccurrences(of: "@@C@@", with: "")
                    .replacingOccurrences(of: "@@/C@@", with: "")
                    .trimmingCharacters(in: .whitespaces)
                let pStyle = NSMutableParagraphStyle()
                pStyle.paragraphSpacingBefore = idx == 0 ? 0 : 12
                pStyle.paragraphSpacing = 5
                pStyle.lineSpacing = 2
                fullAttr.append(NSAttributedString(string: title, attributes: [
                    .font: headingFont,
                    .foregroundColor: NSColor.labelColor,
                    .paragraphStyle: pStyle
                ]))
            } else if line.hasPrefix("@@LI@@") {
                let body = String(line.dropFirst(6)).trimmingCharacters(in: .whitespaces)
                let pStyle = NSMutableParagraphStyle()
                pStyle.firstLineHeadIndent = 2
                pStyle.headIndent = 15
                pStyle.lineSpacing = 3.5
                pStyle.paragraphSpacing = 6
                fullAttr.append(NSAttributedString(string: "• ", attributes: [
                    .font: boldFont,
                    .foregroundColor: NSColor.secondaryLabelColor,
                    .paragraphStyle: pStyle
                ]))
                fullAttr.append(buildStyledInlineText(
                    body,
                    baseFont: bodyFont,
                    boldFont: boldFont,
                    codeFont: codeFont,
                    baseColor: .labelColor,
                    paragraphStyle: pStyle,
                    autoBoldLeadIn: true
                ))
            } else {
                let pStyle = NSMutableParagraphStyle()
                pStyle.paragraphSpacingBefore = idx == 0 ? 0 : 4
                pStyle.paragraphSpacing = 7
                pStyle.lineSpacing = 3.5
                fullAttr.append(buildStyledInlineText(
                    line,
                    baseFont: bodyFont,
                    boldFont: boldFont,
                    codeFont: codeFont,
                    baseColor: idx == 0 ? .secondaryLabelColor : .labelColor,
                    paragraphStyle: pStyle,
                    autoBoldLeadIn: false
                ))
            }
        }

        tv.textStorage?.setAttributedString(fullAttr)
        scroll.documentView = tv
        tv.scroll(.zero)
        return scroll
    }

    private func checkForUpdates(manual: Bool) {
        guard !isCheckingUpdate else { return }
        isCheckingUpdate = true
        if manual {
            showBubble("正在检查更新...", duration: 2.0)
        }
        // Use GitHub web /releases/latest redirect (zero API rate limit on shared corporate IPs!)
        guard let latestURL = URL(string: "https://github.com/\(githubRepo)/releases/latest") else {
            isCheckingUpdate = false
            return
        }
        var req = URLRequest(url: latestURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        req.setValue("PawDesk/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: req) { [weak self] pageData, response, error in
            guard let self = self else { return }
            if let error = error {
                DispatchQueue.main.async {
                    self.isCheckingUpdate = false
                    if manual {
                        self.showAlert(title: "检查更新失败", message: "无法连接 GitHub：\(error.localizedDescription)")
                    }
                }
                return
            }
            guard let finalURL = response?.url,
                  finalURL.path.contains("/releases/tag/"),
                  let tagName = finalURL.path.components(separatedBy: "/releases/tag/").last?.components(separatedBy: "/").first,
                  !tagName.isEmpty else {
                DispatchQueue.main.async {
                    self.isCheckingUpdate = false
                    if manual {
                        self.showAlert(title: "检查更新失败", message: "未获取到有效的 Release 版本信息。")
                    }
                }
                return
            }

            let releaseNotes: String
            if let pageData = pageData, let pageHTML = String(data: pageData, encoding: .utf8) {
                releaseNotes = self.extractReleaseNotes(from: pageHTML)
            } else {
                releaseNotes = ""
            }

            let htmlURL = finalURL.absoluteString
            if !self.isVersion(tagName, newerThan: self.currentVersion) {
                DispatchQueue.main.async {
                    self.isCheckingUpdate = false
                    if manual {
                        self.showBubble("已是最新版本 v\(self.currentVersion) ✅", duration: 2.5)
                        self.showAlert(title: "已是最新版本", message: "当前版本 v\(self.currentVersion) 已经是最新版本（远端最新：\(tagName)）。")
                    }
                }
                return
            }

            // Fetch expanded_assets HTML to find the .zip download link (also zero API rate limit)
            let assetsURLStr = "https://github.com/\(self.githubRepo)/releases/expanded_assets/\(tagName)"
            guard let assetsURL = URL(string: assetsURLStr) else {
                DispatchQueue.main.async { self.isCheckingUpdate = false }
                return
            }
            var assetReq = URLRequest(url: assetsURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
            assetReq.setValue("PawDesk/\(self.currentVersion)", forHTTPHeaderField: "User-Agent")

            URLSession.shared.dataTask(with: assetReq) { [weak self] data, _, _ in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.isCheckingUpdate = false

                    var zipURLStr: String? = nil
                    if let data = data, let html = String(data: data, encoding: .utf8) {
                        let pattern = #"href="(/[^"]+/releases/download/[^"]+\.zip)""#
                        if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
                           let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
                           let range = Range(match.range(at: 1), in: html) {
                            zipURLStr = "https://github.com" + String(html[range])
                        }
                    }

                    self.showBubble("发现新版本 \(tagName) 🎉", duration: 4.0)
                    let alert = NSAlert()
                    alert.messageText = "发现 PawDesk 新版本 \(tagName)"
                    alert.informativeText = "当前版本：v\(self.currentVersion) → 最新版本：\(tagName)"
                    if !releaseNotes.isEmpty {
                        alert.accessoryView = self.makeScrollableNotesView(formatted: releaseNotes)
                    } else {
                        alert.informativeText += "\n\n点击下方按钮即可自动下载并重启更新。"
                    }
                    alert.alertStyle = .informational
                    if zipURLStr != nil {
                        alert.addButton(withTitle: "立即一键更新")
                    } else {
                        alert.addButton(withTitle: "打开下载页面")
                    }
                    alert.addButton(withTitle: "稍后再说")
                    NSApp.activate(ignoringOtherApps: true)
                    let resp = alert.runModal()
                    if resp == .alertFirstButtonReturn {
                        if let z = zipURLStr, let dlURL = URL(string: z) {
                            self.downloadAndInstallUpdate(from: dlURL, versionTag: tagName)
                        } else if let pageURL = URL(string: htmlURL) {
                            NSWorkspace.shared.open(pageURL)
                        }
                    }
                }
            }.resume()
        }.resume()
    }

    private func showAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "好的")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    private func downloadAndInstallUpdate(from url: URL, versionTag: String) {
        showBubble("正在下载 \(versionTag)...", duration: 15.0)
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 120)
        req.setValue("PawDesk/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.downloadTask(with: req) { [weak self] tempURL, _, error in
            let fm = FileManager.default
            let workDir = fm.temporaryDirectory.appendingPathComponent("PawDesk-update-\(UUID().uuidString)")
            let zip = workDir.appendingPathComponent("update.zip")
            let extracted = workDir.appendingPathComponent("extracted")
            var foundAppURL: URL? = nil
            do {
                if let error { throw error }
                guard let tempURL else { throw CocoaError(.fileReadNoSuchFile) }
                try fm.createDirectory(at: extracted, withIntermediateDirectories: true)
                // URLSession removes its temporary file when this callback returns.
                try fm.moveItem(at: tempURL, to: zip)
                let unzip = Process()
                unzip.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
                unzip.arguments = ["-xk", zip.path, extracted.path]
                try unzip.run()
                unzip.waitUntilExit()
                guard unzip.terminationStatus == 0 else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                if let enumerator = fm.enumerator(atPath: extracted.path) {
                    while let item = enumerator.nextObject() as? String {
                        if item.hasSuffix("PawDesk.app") || item.hasSuffix("KunKunPet.app") {
                            foundAppURL = extracted.appendingPathComponent(item)
                            break
                        }
                    }
                }
                let allowedIDs: Set<String> = ["com.local.pawdesk", "com.local.kunkunpet"]
                guard let newApp = foundAppURL,
                      let bundle = Bundle(url: newApp),
                      let bid = bundle.bundleIdentifier,
                      allowedIDs.contains(bid),
                      let executable = bundle.executablePath,
                      fm.isExecutableFile(atPath: executable) else {
                    throw CocoaError(.fileReadCorruptFile)
                }
            } catch {
                try? fm.removeItem(at: workDir)
                DispatchQueue.main.async {
                    self?.showAlert(title: "准备更新失败", message: error.localizedDescription)
                }
                return
            }

            DispatchQueue.main.async {
                guard let self, let newApp = foundAppURL else {
                    try? fm.removeItem(at: workDir)
                    return
                }
                let currentApp = Bundle.main.bundleURL
                do {
                    let replacementDir = try fm.url(
                        for: .itemReplacementDirectory, in: .userDomainMask,
                        appropriateFor: currentApp, create: true
                    )
                    defer { try? fm.removeItem(at: replacementDir) }
                    let stagedApp = replacementDir.appendingPathComponent("PawDesk.app")
                    try fm.copyItem(at: newApp, to: stagedApp)
                    _ = try fm.replaceItemAt(currentApp, withItemAt: stagedApp, options: .usingNewMetadataOnly)
                } catch {
                    try? fm.removeItem(at: workDir)
                    self.showAlert(title: "安装更新失败", message: error.localizedDescription)
                    return
                }
                try? fm.removeItem(at: workDir)
                let reopen = Process()
                reopen.executableURL = URL(fileURLWithPath: "/usr/bin/open")
                reopen.arguments = ["-n", currentApp.path]
                do {
                    try reopen.run()
                    NSApp.terminate(nil)
                } catch {
                    self.showAlert(title: "更新已安装", message: "请重新打开 PawDesk。")
                }
            }
        }.resume()
    }

    private func handleLeftClick() {
        let now = Date()
        lastActivityTime = now
        skitQueue.removeAll()
        wanderTarget = nil
        peekEndTime = nil
        triggerSpringImpulse(sx: 0.14, sy: -0.14)

        recentClickTimes = recentClickTimes.filter { now.timeIntervalSince($0) < 2.4 }
        recentClickTimes.append(now)

        if recentClickTimes.count >= 4, triggerActionById(activeRapidClickActionId, showQuote: true) {
            recentClickTimes.removeAll()
            return
        }
        if recentClickTimes.count == 2,
           now.timeIntervalSince(recentClickTimes[0]) < 0.45,
           triggerActionById(activeDoubleClickActionId, showQuote: true) {
            return
        }

        triggerRandomAction()
    }

    private func senseMouseMicroInteractions(mouse: NSPoint, now: Date) {
        let dx = mouse.x - lastGlobalMouse.x
        let dy = mouse.y - lastGlobalMouse.y
        let speed = hypot(dx, dy)
        lastGlobalMouse = mouse

        guard !isDragging, presentedReminder == nil, state != .typing, !isEscapingText else {
            return
        }

        let petCenterX = window.frame.midX + smoothPeekShift
        let petCenterY = window.frame.minY + 6 + petSize * 0.48
        let dist = hypot(mouse.x - petCenterX, mouse.y - petCenterY)

        // 1. Edge-peek pop-out when the user brings the cursor near the peeking pet
        if state == .peek && dist < 145 {
            peekEndTime = nil
            lastActivityTime = now
            setState(.idle)
            triggerSpringImpulse(sx: -0.11, sy: 0.13)
            scheduleNextIdleSwitch()
            if let q = activePeekQuotes.randomElement(), !q.isEmpty {
                showBubble(q, duration: 2.3)
            } else {
                showBubble("被你发现啦 👀", duration: 2.0)
            }
            return
        }

        // 2. High-speed cursor swipe startle (disabled in Quiet mode)
        if activityLevel != .quiet,
           (state == .idle || state == .walk),
           actionEndTime == nil,
           dist < 95,
           speed > 44,
           now.timeIntervalSince(lastStartleTime) > 14.0 {
            lastStartleTime = now
            lastActivityTime = now
            skitQueue.removeAll()
            wanderTarget = nil
            peekEndTime = nil
            glideVelX = (dx >= 0 ? 7.5 : -7.5)
            glideVelY = activeFloatIdle ? 2.8 : 0
            triggerSpringImpulse(sx: -0.14, sy: 0.18)
            let startleQuote = activeStartleQuotes.randomElement()
            if let sid = activeRapidClickActionId,
               let idx = extraActions.firstIndex(where: { $0.id == sid }) {
                triggerExtraAction(at: idx, showActionQuote: true, customDuration: 1.8, customQuote: startleQuote)
            } else if let q = startleQuote, !q.isEmpty {
                showBubble(q, duration: 2.0)
            }
            return
        }

        // 3. Gentle hover petting (3+ horizontal back-and-forth strokes over pet body within 1.5s)
        if (state == .idle || state == .sleep),
           actionEndTime == nil,
           now.timeIntervalSince(lastPettingTime) > 9.0 {
            if dist < petSize * 0.44 && abs(dx) > 2.0 && abs(dx) < 28.0 && abs(dy) < 22.0 {
                let signX = dx > 0 ? 1 : -1
                if petHoverLastSignX != 0 && signX != petHoverLastSignX {
                    petHoverFlipTimes = petHoverFlipTimes.filter { now.timeIntervalSince($0) < 1.5 }
                    petHoverFlipTimes.append(now)
                    triggerSpringImpulse(sx: 0.05, sy: -0.05)
                    if petHoverFlipTimes.count >= 3 {
                        petHoverFlipTimes.removeAll()
                        lastPettingTime = now
                        lastActivityTime = now
                        skitQueue.removeAll()
                        triggerSpringImpulse(sx: 0.13, sy: -0.12)
                        let fallbackQuote = (state == .sleep && !activeWakeQuote.isEmpty) ? activeWakeQuote : activeAction1Quote
                        let petQuote = activePetQuotes.randomElement() ?? fallbackQuote
                        if !basketballFrames.isEmpty {
                            setState(.basketball)
                            actionEndTime = now.addingTimeInterval(2.6)
                        } else if state == .sleep {
                            setState(.idle)
                        }
                        if !petQuote.isEmpty {
                            showBubble(petQuote, duration: 2.4)
                        }
                    }
                }
                petHoverLastSignX = signX
            } else if dist > petSize * 0.65 {
                petHoverLastSignX = 0
            }
        }
    }

    private func triggerRandomAction() {
        var actions: [PetState] = []
        if !basketballFrames.isEmpty && activeAction1Weight > 0 {
            for _ in 0..<activeAction1Weight { actions.append(.basketball) }
        }
        if !danceFrames.isEmpty && activeAction2Weight > 0 {
            for _ in 0..<activeAction2Weight { actions.append(.dance) }
        }
        for (idx, extra) in extraActions.enumerated() where extra.randomWeight > 0 {
            for _ in 0..<extra.randomWeight {
                actions.append(.extraAction(idx))
            }
        }
        if let picked = actions.randomElement() {
            switch picked {
            case .extraAction(let idx):
                triggerExtraAction(at: idx, showActionQuote: true)
                return
            default:
                setState(picked)
                actionEndTime = Date().addingTimeInterval(3.5)
            }
        }
        if let quote = quotes.randomElement(), !quote.isEmpty {
            showBubble(quote, duration: 2.8)
        }
    }

    private func renderStyledAction(frames: [NSImage], fps: Double, style: String, pingPong: Bool, defaultTilt: Bool) -> (bob: CGFloat, tilt: CGFloat, shakeX: CGFloat) {
        guard !frames.isEmpty else {
            petView.currentImage = idleFrames.first
            return (0, 0, 0)
        }
        petView.faceLeft = false
        switch style {
        case "once":
            let elapsed = max(0, tick - stateStartTick)
            let idx = min(Int(elapsed * fps), frames.count - 1)
            petView.currentImage = frames[idx]
            return (0, 0, 0)
        case "evil":
            let elapsed = max(0, tick - stateStartTick)
            let idx: Int
            if elapsed < 0.32 || frames.count <= 1 {
                idx = 0
            } else {
                let tailCount = max(1, frames.count - 1)
                idx = 1 + frameIndex(count: tailCount, fps: max(fps, 5.2), pingPong: true, elapsed: elapsed - 0.32)
            }
            petView.currentImage = frames[idx]
            return (CGFloat(sin(tick * 6.0) * 2.2), CGFloat(sin(tick * 18.0) * 1.6), 0)
        case "float":
            let idx = frameIndex(count: frames.count, fps: fps, pingPong: pingPong)
            petView.currentImage = frames[idx]
            return (CGFloat(4.0 + sin(tick * 3.2) * 3.8), CGFloat(sin(tick * 2.2) * 1.6), 0)
        case "shock":
            let idx = frameIndex(count: frames.count, fps: fps, pingPong: pingPong)
            petView.currentImage = frames[idx]
            return (CGFloat(sin(tick * 28.0) * 2.5), CGFloat(sin(tick * 24.0) * 3.5), CGFloat(sin(tick * 42.0) * 3.2))
        case "calm":
            let idx = frameIndex(count: frames.count, fps: fps, pingPong: pingPong)
            petView.currentImage = frames[idx]
            return (activeFloatIdle ? CGFloat(sin(tick * 1.6) * 1.8) : 0, 0, 0)
        default:
            let idx = frameIndex(count: frames.count, fps: fps, pingPong: pingPong)
            petView.currentImage = frames[idx]
            return (CGFloat(abs(sin(tick * 4.5)) * 2.0), defaultTilt ? CGFloat(sin(tick * 4.5) * 2.5) : 0, 0)
        }
    }

    private func showBubble(_ text: String, duration: TimeInterval) {
        let now = Date()
        petView.bubbleText = text
        bubbleStartTime = now
        bubbleEndTime = now.addingTimeInterval(duration)
    }

    private func startLoop() {
        Timer.scheduledTimer(withTimeInterval: frameDT, repeats: true) { [weak self] _ in
            self?.updateFrame()
        }
    }

    private func updateFrame() {
        tick += frameDT
        let now = Date()

        // Track active vs slack (摸鱼) seconds & decay typing combo after 2.5s pause
        let curMouse = NSEvent.mouseLocation
        if hypot(curMouse.x - lastObservedMousePos.x, curMouse.y - lastObservedMousePos.y) > 2.0 {
            lastObservedMousePos = curMouse
            lastHumanActivityTime = now
        }
        if now.timeIntervalSince(lastStatsSampleTime) >= 1.0 {
            let dt = min(5.0, now.timeIntervalSince(lastStatsSampleTime))
            lastStatsSampleTime = now
            rolloverDailyStatsIfNeeded(at: now)
            if now.timeIntervalSince(lastHumanActivityTime) <= 60.0 {
                todayActiveSeconds += dt
            } else {
                todaySlackSeconds += dt
            }
            if now.timeIntervalSince(lastStatsPersistTime) >= 15.0 {
                lastStatsPersistTime = now
                saveDailyStats()
            }
        }
        if currentCombo > 0 && now.timeIntervalSince(lastKeyPressTime) > 2.5 {
            currentCombo = 0
        }
        if state != .typing {
            petView.rageComboCount = 0
        }

        updateFullscreenVisibility(force: false)
        if isHiddenForFullscreen {
            return
        }

        // 1. Smooth speech bubble fade-in / fade-out
        if let end = bubbleEndTime {
            if now > end {
                petView.bubbleText = nil
                bubbleEndTime = nil
                petView.bubbleAlpha = 0
                petView.bubbleLiftY = 0
            } else {
                let fadeIn = min(1.0, max(0.0, now.timeIntervalSince(bubbleStartTime) / 0.16))
                let fadeOut = min(1.0, max(0.0, end.timeIntervalSince(now) / 0.28))
                petView.bubbleAlpha = CGFloat(min(fadeIn, fadeOut))
                petView.bubbleLiftY = (1.0 - CGFloat(fadeIn)) * (-5.0) + (1.0 - CGFloat(fadeOut)) * 4.0
            }
        }

        // 2. 60fps spring squash & stretch + subtle organic breathing scale
        let dtCG = CGFloat(frameDT)
        let springK: CGFloat = 210.0
        let springDamp: CGFloat = 14.5
        springVelX += ((1.0 - springScaleX) * springK - springVelX * springDamp) * dtCG
        springVelY += ((1.0 - springScaleY) * springK - springVelY * springDamp) * dtCG
        springScaleX = max(0.76, min(1.26, springScaleX + springVelX * dtCG))
        springScaleY = max(0.76, min(1.26, springScaleY + springVelY * dtCG))

        let breathFreq = (state == .sleep) ? 1.55 : 2.35
        let breathAmp: CGFloat = (state == .idle || state == .sleep || state == .peek) ? 0.016 : 0.0
        let breath = CGFloat(sin(tick * breathFreq)) * breathAmp
        petView.scaleX = springScaleX * (1.0 - breath * 0.6)
        petView.scaleY = springScaleY * (1.0 + breath)

        // 3. Post-drag / startle release inertia glide with soft screen-edge bounce
        if !isDragging && (abs(glideVelX) > 0.15 || abs(glideVelY) > 0.15) {
            let curScreen = window.screen ?? NSScreen.main
            let v = curScreen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
            var origin = window.frame.origin
            origin.x += glideVelX
            origin.y += glideVelY
            var hitWall = false
            if origin.x < v.minX {
                origin.x = v.minX
                glideVelX = -glideVelX * 0.45
                hitWall = true
            } else if origin.x + window.frame.width > v.maxX {
                origin.x = v.maxX - window.frame.width
                glideVelX = -glideVelX * 0.45
                hitWall = true
            }
            if origin.y < v.minY {
                origin.y = v.minY
                glideVelY = -glideVelY * 0.45
                hitWall = true
            } else if origin.y + window.frame.height > v.maxY {
                origin.y = v.maxY - window.frame.height
                glideVelY = -glideVelY * 0.45
                hitWall = true
            }
            if hitWall {
                triggerSpringImpulse(sx: 0.08, sy: -0.07)
            }
            window.setFrameOrigin(origin)
            glideVelX *= 0.87
            glideVelY *= 0.87
            if abs(glideVelX) <= 0.15 { glideVelX = 0 }
            if abs(glideVelY) <= 0.15 { glideVelY = 0 }
        }

        // 4. Typing, action, skit, and peek timers
        if let tEnd = typingEndTime, now > tEnd {
            typingEndTime = nil
            if state == .typing {
                if pendingTypingBurst {
                    pendingTypingBurst = false
                    if !triggerActionById(activeTypingBurstActionId, showQuote: true) {
                        setState(.idle)
                    }
                    scheduleNextIdleSwitch()
                } else {
                    setState(.idle)
                    scheduleNextIdleSwitch()
                }
            }
        }

        if let end = actionEndTime, now > end {
            actionEndTime = nil
            if !advanceSkitIfNeeded() {
                setState(.idle)
                scheduleNextIdleSwitch()
            }
        }

        if state == .peek, let pEnd = peekEndTime, now > pEnd {
            peekEndTime = nil
            setState(.idle)
            scheduleNextIdleSwitch()
        }

        // 5. Optional skin-configured gradual auto-sleep after sustained inactivity
        if let sleepThreshold = activeAutoSleepSeconds,
           !sleepFrames.isEmpty,
           state == .idle,
           !isDragging,
           !isEscapingText,
           skitQueue.isEmpty,
           now.timeIntervalSince(lastActivityTime) > sleepThreshold {
            if extraActions.contains(where: { $0.id == "doodle" }) && Double.random(in: 0..<1) < 0.65 {
                startSkit([
                    SkinSkitStepConfig(action: "doodle", duration: 2.3, quote: "……有点困了"),
                    SkinSkitStepConfig(action: "sleep", duration: nil, quote: activeSleepQuote.isEmpty ? nil : activeSleepQuote)
                ])
            } else {
                setState(.sleep)
                if !activeSleepQuote.isEmpty {
                    showBubble(activeSleepQuote, duration: 2.2)
                }
            }
        }

        // 6. Autonomous life scheduler paced by activityLevel (wander / edge peek / mini skits / weighted specials)
        if actionEndTime == nil && typingEndTime == nil && autoWalk && !isDragging && state != .sleep && state != .peek && skitQueue.isEmpty && !isEscapingText && now > nextIdleWalkSwitch {
            if state == .idle {
                let roll = Double.random(in: 0..<1)
                let wanderCut: Double
                let peekCut: Double
                let skitCut: Double
                let quoteProb: Double
                switch activityLevel {
                case .quiet:
                    wanderCut = 0.45; peekCut = 0.70; skitCut = 0.85; quoteProb = 0.30
                case .normal:
                    wanderCut = 0.35; peekCut = 0.53; skitCut = 0.75; quoteProb = 0.50
                case .lively:
                    wanderCut = 0.28; peekCut = 0.44; skitCut = 0.74; quoteProb = 0.65
                }

                if roll < wanderCut && !walkFrames.isEmpty {
                    startSmoothWander()
                } else if roll < peekCut && !walkFrames.isEmpty {
                    startEdgePeek()
                } else if roll < skitCut && !activeSkits.isEmpty, let skit = activeSkits.randomElement(), !skit.isEmpty {
                    startSkit(skit)
                } else {
                    var specials: [PetState] = []
                    if !basketballFrames.isEmpty && activeAction1Weight > 0 {
                        for _ in 0..<activeAction1Weight { specials.append(.basketball) }
                    }
                    if !danceFrames.isEmpty && activeAction2Weight > 0 {
                        for _ in 0..<activeAction2Weight { specials.append(.dance) }
                    }
                    for (idx, extra) in extraActions.enumerated() where extra.randomWeight > 0 {
                        for _ in 0..<extra.randomWeight {
                            specials.append(.extraAction(idx))
                        }
                    }
                    if let next = specials.randomElement() {
                        switch next {
                        case .extraAction(let idx):
                            let showQuote = Double.random(in: 0..<1) < quoteProb
                            triggerExtraAction(at: idx, showActionQuote: showQuote)
                        default:
                            setState(next)
                            actionEndTime = now.addingTimeInterval(Double.random(in: 3.0...4.0))
                            if Double.random(in: 0..<1) < quoteProb, let q = quotes.randomElement(), !q.isEmpty {
                                showBubble(q, duration: 2.6)
                            }
                        }
                        scheduleNextIdleSwitch()
                    } else if !walkFrames.isEmpty {
                        startSmoothWander()
                    } else {
                        scheduleNextIdleSwitch()
                    }
                }
            } else if state == .walk && !isEscapingText {
                wanderTarget = nil
                peekEndTime = nil
                setState(.idle)
                scheduleNextIdleSwitch()
            }
        }

        // 7. Mouse sensing + tight click-through hitbox (tracks horizontal peek shift)
        let mouse = NSEvent.mouseLocation
        petView.mouseScreenPos = mouse
        senseMouseMicroInteractions(mouse: mouse, now: now)

        let hitW = petSize * 0.66
        let hitH = petSize * 0.76
        let hitRect = NSRect(
            x: window.frame.midX + smoothPeekShift - hitW / 2,
            y: window.frame.minY + 8,
            width: hitW,
            height: hitH
        )
        window.ignoresMouseEvents = !isDragging && !hitRect.contains(mouse)
        petView.trackEyes = false
        petView.isTyping = false

        if renderReminder(at: now) {
            petView.horizontalShift = 0
            petView.scaleX = 1.0
            petView.scaleY = 1.0
            petView.topBendX = 0
            petView.topStretchY = 0
            syncCrossScreenMirror()
            return
        }

        func stepTopFlameSpring(targetX: CGFloat, targetY: CGFloat) {
            let bendK: CGFloat = 165.0
            let bendDamp: CGFloat = 11.0
            topBendVelX += ((targetX - topBendX) * bendK - topBendVelX * bendDamp) * dtCG
            topBendX = max(-32.0, min(32.0, topBendX + topBendVelX * dtCG))
            topStretchVelY += ((targetY - topStretchY) * bendK - topStretchVelY * bendDamp) * dtCG
            topStretchY = max(-8.0, min(16.0, topStretchY + topStretchVelY * dtCG))
            petView.topBendX = activeFloatIdle ? topBendX : 0
            petView.topStretchY = activeFloatIdle ? topStretchY : 0
        }

        var targetBob: CGFloat = 0
        var targetTilt: CGFloat = 0
        var targetShakeX: CGFloat = 0
        var targetPeekShift: CGFloat = 0

        if isDragging {
            dragVelX *= 0.86
            dragVelY *= 0.86
            let velTilt = max(-14.0, min(14.0, dragVelX * 0.45))
            let speedMag = min(1.0, hypot(dragVelX, dragVelY) / 28.0)
            petView.scaleX = springScaleX * (1.0 - speedMag * 0.06)
            petView.scaleY = springScaleY * (1.0 + speedMag * 0.08)

            // Responsive directional top-flame wind-bend: drags right -> flame whips left; drags left -> flame whips right
            let signX: CGFloat = dragVelX >= 0 ? -1.0 : 1.0
            let bendMagX = min(28.0, pow(abs(dragVelX), 0.78) * 3.8)
            let targetBendX: CGFloat = activeFloatIdle ? (signX * bendMagX) : 0
            let targetStretchY: CGFloat = activeFloatIdle ? max(-5.0, min(14.0, -dragVelY * 0.45)) : 0
            stepTopFlameSpring(targetX: targetBendX, targetY: targetStretchY)

            if !dragFrames.isEmpty {
                let idx = frameIndex(count: dragFrames.count, fps: 7.2, pingPong: true)
                petView.currentImage = dragFrames[idx]
                petView.faceLeft = false
                targetBob = CGFloat(sin(tick * 13.0) * 1.4)
                targetTilt = velTilt + CGFloat(sin(tick * 10.0) * 3.5)
            } else if !danceFrames.isEmpty {
                let idx = frameIndex(count: danceFrames.count, fps: 5.5, pingPong: false)
                petView.currentImage = danceFrames[idx]
                targetTilt = velTilt + CGFloat(sin(tick * 8.0) * 3.5)
            } else {
                petView.currentImage = idleFrames.first
                targetTilt = velTilt + CGFloat(sin(tick * 8.0) * 3.5)
            }
            smoothBob += (targetBob - smoothBob) * 0.24
            smoothTilt += (targetTilt - smoothTilt) * 0.24
            smoothShakeX += (0 - smoothShakeX) * 0.35
            smoothPeekShift += (0 - smoothPeekShift) * 0.25
            petView.bobOffset = smoothBob
            petView.tiltAngle = smoothTilt
            petView.shakeOffsetX = smoothShakeX
            petView.horizontalShift = smoothPeekShift
            petView.needsDisplay = true
            syncCrossScreenMirror()
            return
        }

        func evaluateNaturalBlink() -> Bool {
            guard idleFrames.count > 1 else { return false }
            if tick >= nextBlinkTick && tick < nextBlinkTick + 0.13 {
                return true
            }
            if tick >= nextBlinkTick + 0.13 {
                if pendingDoubleBlink {
                    pendingDoubleBlink = false
                    nextBlinkTick = tick + Double.random(in: 2.6...5.4)
                } else if Double.random(in: 0..<1) < 0.22 {
                    pendingDoubleBlink = true
                    nextBlinkTick = tick + 0.12
                } else {
                    nextBlinkTick = tick + Double.random(in: 2.6...5.4)
                }
            }
            return false
        }

        switch state {
        case .idle:
            if evaluateNaturalBlink() {
                petView.currentImage = idleFrames[1]
                petView.trackEyes = false
            } else {
                petView.currentImage = idleEyesImg ?? idleFrames.first
                petView.trackEyes = (idleEyesImg != nil)
            }
            petView.faceLeft = false

            // Curious subtle lean toward nearby cursor
            let petCX = window.frame.midX
            let petCY = window.frame.minY + 6 + petSize * 0.48
            let cdx = mouse.x - petCX
            let cdy = mouse.y - petCY
            let cdist = hypot(cdx, cdy)
            let curiosity: CGFloat = cdist < 190 ? (1.0 - cdist / 190.0) : 0.0
            let curiousTilt = max(-4.8, min(4.8, -(cdx / 190.0) * 5.2 * curiosity))
            let curiousBob = max(-2.5, min(3.5, (cdy / 190.0) * 3.0 * curiosity))

            if activeFloatIdle {
                targetBob = CGFloat(sin(tick * 2.4) * 3.0) + curiousBob
                targetTilt = CGFloat(sin(tick * 1.5) * 1.2) + curiousTilt
            } else {
                targetBob = curiousBob * 0.4
                targetTilt = curiousTilt * 0.85
            }

            // Periodic care Easter egg (e.g. every 30 min of active use)
            if let careId = activeCareActionId,
               actionEndTime == nil && typingEndTime == nil && !isDragging,
               Date().timeIntervalSince(lastCareTriggerTime) >= activeCareIntervalSeconds {
                lastCareTriggerTime = Date()
                _ = triggerActionById(careId, showQuote: true)
            }

            // Periodically check if screen content scrolled/changed under the pet
            if avoidText && !isCheckingText && now.timeIntervalSince(lastTextCheckTime) > 1.5 {
                lastTextCheckTime = now
                checkUnderSelfAndEscapeAsync()
            }

            // Cross-screen follow: if user's mouse stays on another monitor for > 4s, walk over to join them
            if followMouseScreen && NSScreen.screens.count > 1 && actionEndTime == nil && typingEndTime == nil {
                if let mouseScreen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }),
                   let petScreen = window.screen,
                   mouseScreen != petScreen {
                    if let since = mouseOtherScreenSince {
                        if now.timeIntervalSince(since) > 4.0 {
                            mouseOtherScreenSince = nil
                            let vFrame = mouseScreen.visibleFrame
                            let targetX = max(vFrame.minX + 10, min(vFrame.maxX - window.frame.width - 10, mouse.x - window.frame.width / 2))
                            let targetY = vFrame.minY + 14
                            startWalking(to: NSPoint(x: targetX, y: targetY), on: mouseScreen)
                            if Double.random(in: 0..<1) < 0.35, let q = crossScreenQuotes.randomElement(), !q.isEmpty {
                                showBubble(q, duration: 2.0)
                            }
                        }
                    } else {
                        mouseOtherScreenSince = now
                    }
                } else {
                    mouseOtherScreenSince = nil
                }
            }
        case .peek:
            if evaluateNaturalBlink() {
                petView.currentImage = idleFrames[1]
                petView.trackEyes = false
            } else {
                petView.currentImage = idleEyesImg ?? idleFrames.first
                petView.trackEyes = (idleEyesImg != nil)
            }
            petView.faceLeft = false
            targetPeekShift = peekOnRightEdge ? (petSize * 0.34) : (-petSize * 0.34)
            targetTilt = peekOnRightEdge ? 11.0 : -11.0
            targetBob = activeFloatIdle ? CGFloat(sin(tick * 2.1) * 2.2) : 0
        case .walk:
            let idx = frameIndex(count: walkFrames.count, fps: 5.0, pingPong: false)
            petView.currentImage = walkFrames.isEmpty ? nil : walkFrames[idx]
            targetBob = activeFloatIdle
                ? CGFloat(sin(tick * 4.2) * 3.0)
                : CGFloat(abs(sin(tick * 4.5)) * 1.5)

            // 1. Escaping text or cross-screen summoned path (60fps step)
            if isEscapingText, let target = escapeTarget {
                var origin = window.frame.origin
                let dx = target.x - origin.x
                let dy = target.y - origin.y
                let dist = hypot(dx, dy)
                if dist <= 3.5 {
                    window.setFrameOrigin(target)
                    if !walkWaypoints.isEmpty {
                        escapeTarget = walkWaypoints.removeFirst()
                    } else {
                        isEscapingText = false
                        escapeTarget = nil
                        scheduleNextIdleSwitch()
                        if Double.random(in: 0..<1) < 0.30, triggerActionById(activeEscapeDoneActionId, showQuote: true) {
                            // Trigger post-escape Easter egg
                        } else {
                            setState(.idle)
                            petView.currentImage = idleEyesImg ?? idleFrames.first
                            petView.faceLeft = false
                        }
                    }
                } else {
                    let speed: CGFloat = 1.4
                    origin.x += (dx / dist) * speed
                    origin.y += (dy / dist) * speed
                    if abs(dy) > abs(dx) {
                        let frames = dy > 0 ? moveUpFrames : moveDownFrames
                        let fIdx = frameIndex(count: frames.count, fps: 5.0, pingPong: false)
                        petView.currentImage = frames.isEmpty ? idleFrames.first : frames[fIdx]
                        petView.faceLeft = false
                    } else {
                        petView.faceLeft = dx < 0
                        targetTilt = dx < 0 ? 3.0 : -3.0
                    }
                    window.setFrameOrigin(origin)
                }
                break
            }

            // 2. Smooth eased 2D wander or edge-peek approach
            if let target = wanderTarget {
                var origin = window.frame.origin
                let dx = target.x - origin.x
                let dy = target.y - origin.y
                let dist = hypot(dx, dy)
                if dist <= 3.0 {
                    window.setFrameOrigin(target)
                    wanderTarget = nil
                    if peekEndTime != nil {
                        peekEndTime = now.addingTimeInterval(Double.random(in: 11.0...20.0))
                        setState(.peek)
                        triggerSpringImpulse(sx: -0.06, sy: 0.06)
                    } else {
                        setState(.idle)
                        scheduleNextIdleSwitch()
                    }
                } else {
                    if avoidText && peekEndTime == nil && !isCheckingText && now.timeIntervalSince(lastTextCheckTime) > 0.35 {
                        lastTextCheckTime = now
                        checkTextAheadAsync()
                    }
                    let progress = max(0.0, min(1.0, 1.0 - Double(dist / max(1.0, wanderStartDist))))
                    let ease = sin(progress * .pi)
                    let speed = CGFloat(0.55 + 0.90 * ease)
                    origin.x += (dx / dist) * speed
                    origin.y += (dy / dist) * speed
                    direction = dx >= 0 ? 1.0 : -1.0
                    if abs(dy) > abs(dx) * 1.15 && !(dy > 0 ? moveUpFrames : moveDownFrames).isEmpty {
                        let frames = dy > 0 ? moveUpFrames : moveDownFrames
                        let fIdx = frameIndex(count: frames.count, fps: 5.0, pingPong: false)
                        petView.currentImage = frames[fIdx]
                        petView.faceLeft = false
                    } else {
                        petView.faceLeft = dx < 0
                        targetTilt = dx < 0 ? 3.2 : -3.2
                    }
                    window.setFrameOrigin(origin)
                }
                break
            }

            // 3. Fallback horizontal multi-monitor seamless walking (60fps step)
            petView.faceLeft = direction < 0
            targetTilt = direction < 0 ? 2.6 : -2.6

            if avoidText && !isCheckingText && now.timeIntervalSince(lastTextCheckTime) > 0.35 {
                lastTextCheckTime = now
                checkTextAheadAsync()
            }

            let curScreen = window.screen ?? NSScreen.main
            let curVisible = curScreen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
            var origin = window.frame.origin
            origin.x += direction * 0.65

            let probeX = direction > 0 ? (origin.x + window.frame.width) : origin.x
            let probeY = origin.y + window.frame.height / 2
            let nextScreen = NSScreen.screens.first(where: { $0.frame.contains(NSPoint(x: probeX, y: probeY)) })

            if let targetScreen = nextScreen {
                if targetScreen != curScreen {
                    let v = targetScreen.visibleFrame
                    if origin.y < v.minY { origin.y = v.minY + 6 }
                    if origin.y + window.frame.height > v.maxY { origin.y = v.maxY - window.frame.height - 6 }
                }
            } else {
                if origin.x + window.frame.width >= curVisible.maxX {
                    origin.x = curVisible.maxX - window.frame.width
                    direction = -1.0
                } else if origin.x <= curVisible.minX {
                    origin.x = curVisible.minX
                    direction = 1.0
                }
            }
            window.setFrameOrigin(origin)
        case .basketball:
            (targetBob, targetTilt, targetShakeX) = renderStyledAction(
                frames: basketballFrames, fps: 5.2, style: activeAction1Style, pingPong: activeAction1PingPong, defaultTilt: false
            )
        case .dance:
            (targetBob, targetTilt, targetShakeX) = renderStyledAction(
                frames: danceFrames, fps: 5.2, style: activeAction2Style, pingPong: activeAction2PingPong, defaultTilt: true
            )
        case .extraAction(let idx):
            if idx >= 0 && idx < extraActions.count {
                let extra = extraActions[idx]
                (targetBob, targetTilt, targetShakeX) = renderStyledAction(
                    frames: extra.frames, fps: extra.fps, style: extra.style, pingPong: extra.pingPong, defaultTilt: false
                )
            } else {
                setState(.idle)
            }
        case .sleep:
            let idx = frameIndex(count: sleepFrames.count, fps: 1.85, pingPong: true)
            petView.currentImage = sleepFrames.isEmpty ? idleFrames.first : sleepFrames[idx]
            petView.faceLeft = false
            targetBob = CGFloat(sin(tick * 1.45) * 2.4)
            targetTilt = CGFloat(sin(tick * 0.95) * 2.2)
        case .typing:
            if currentCombo >= 100 {
                petView.rageComboCount = currentCombo
                targetShakeX = CGFloat(sin(tick * 42.0) * 2.0)
                if !rageTypeFrames.isEmpty {
                    let idx = rageFrameIndex % rageTypeFrames.count
                    petView.currentImage = rageTypeFrames[idx]
                    petView.trackEyes = false
                    petView.isTyping = false
                    targetBob = (typingHand == 0 ? 2.4 : 0.0)
                    targetTilt = CGFloat(sin(tick * 28.0) * 1.8)
                } else if !typeFrames.isEmpty {
                    let idx = typingHand % typeFrames.count
                    petView.currentImage = typeFrames[idx]
                    petView.trackEyes = false
                    petView.isTyping = false
                    targetBob = (typingHand == 0 ? 2.4 : 0.0)
                    targetTilt = CGFloat(sin(tick * 28.0) * 2.0)
                } else {
                    petView.currentImage = idleEyesImg ?? idleFrames.first
                    petView.trackEyes = (idleEyesImg != nil)
                    petView.isTyping = true
                    petView.typingHand = typingHand
                    targetBob = (typingHand == 0 ? 2.4 : 0.0)
                    targetTilt = (typingHand == 0 ? -2.2 : 2.2)
                }
            } else {
                petView.rageComboCount = 0
                if !typeFrames.isEmpty {
                    let idx = typingHand % typeFrames.count
                    petView.currentImage = typeFrames[idx]
                    petView.trackEyes = false
                    petView.isTyping = false
                    targetBob = (typingHand == 0 ? 1.5 : 0.0)
                    targetTilt = 0
                } else {
                    petView.currentImage = idleEyesImg ?? idleFrames.first
                    petView.trackEyes = (idleEyesImg != nil)
                    petView.isTyping = true
                    petView.typingHand = typingHand
                    targetBob = (typingHand == 0 ? 1.5 : 0.0)
                    targetTilt = (typingHand == 0 ? -1.5 : 1.5)
                }
            }
        }

        // 8. 60fps damped Lerp smoothing + elastic top-flame recovery (with glide trail)
        let glideTargetBendX: CGFloat = (activeFloatIdle && abs(glideVelX) > 0.2) ? max(-24.0, min(24.0, -glideVelX * 1.5)) : 0
        let glideTargetStretchY: CGFloat = (activeFloatIdle && abs(glideVelY) > 0.2) ? max(-5.0, min(10.0, -glideVelY * 0.35)) : 0
        stepTopFlameSpring(targetX: glideTargetBendX, targetY: glideTargetStretchY)

        let lerpRate: CGFloat = (abs(targetShakeX) > 0.1) ? 0.55 : 0.22
        smoothBob += (targetBob - smoothBob) * lerpRate
        smoothTilt += (targetTilt - smoothTilt) * lerpRate
        smoothShakeX += (targetShakeX - smoothShakeX) * 0.55
        smoothPeekShift += (targetPeekShift - smoothPeekShift) * 0.16
        petView.bobOffset = smoothBob
        petView.tiltAngle = smoothTilt
        petView.shakeOffsetX = smoothShakeX
        petView.horizontalShift = smoothPeekShift

        petView.needsDisplay = true
        syncCrossScreenMirror()
    }

    private func syncCrossScreenMirror() {
        guard window != nil, mirrorWindow != nil else { return }
        if isHiddenForFullscreen {
            if mirrorWindow.isVisible {
                mirrorWindow.orderOut(nil)
            }
            return
        }
        let wf = window.frame
        let primaryScreen = window.screen
        guard let otherScreen = NSScreen.screens.first(where: { $0 != primaryScreen && $0.frame.intersects(wf) }) else {
            if mirrorWindow.isVisible {
                mirrorWindow.orderOut(nil)
            }
            return
        }
        let inter = wf.intersection(otherScreen.frame)
        guard inter.width >= 1 && inter.height >= 1 else {
            if mirrorWindow.isVisible {
                mirrorWindow.orderOut(nil)
            }
            return
        }
        mirrorPetView.currentImage = petView.currentImage
        mirrorPetView.faceLeft = petView.faceLeft
        mirrorPetView.bobOffset = petView.bobOffset
        mirrorPetView.shakeOffsetX = petView.shakeOffsetX
        mirrorPetView.horizontalShift = petView.horizontalShift
        mirrorPetView.tiltAngle = petView.tiltAngle
        mirrorPetView.scaleX = petView.scaleX
        mirrorPetView.scaleY = petView.scaleY
        mirrorPetView.topBendX = petView.topBendX
        mirrorPetView.topStretchY = petView.topStretchY
        mirrorPetView.bubbleText = petView.bubbleText
        mirrorPetView.bubbleAlpha = petView.bubbleAlpha
        mirrorPetView.bubbleLiftY = petView.bubbleLiftY
        mirrorPetView.reminderText = petView.reminderText
        mirrorPetView.trackEyes = petView.trackEyes
        mirrorPetView.mouseScreenPos = petView.mouseScreenPos
        mirrorPetView.eyeConfig = petView.eyeConfig
        mirrorPetView.isTyping = petView.isTyping
        mirrorPetView.typingHand = petView.typingHand
        mirrorPetView.rageComboCount = petView.rageComboCount
        mirrorPetView.virtualBoundsSize = wf.size
        mirrorPetView.virtualWinOrigin = wf.origin
        mirrorPetView.renderOffset = NSPoint(x: wf.minX - inter.minX, y: wf.minY - inter.minY)

        mirrorWindow.setFrame(inter, display: true)
        mirrorPetView.frame = NSRect(origin: .zero, size: inter.size)
        if !mirrorWindow.isVisible {
            mirrorWindow.orderFrontRegardless()
        }
        mirrorPetView.needsDisplay = true
    }

    private func displayID(for screen: NSScreen) -> CGDirectDisplayID? {
        return (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }

    private func rotateCGImage(_ src: CGImage, degrees: CGFloat) -> CGImage? {
        let w = CGFloat(src.width)
        let h = CGFloat(src.height)
        let dim = Int(ceil(hypot(w, h)))
        guard dim > 0,
              let ctx = CGContext(
                data: nil,
                width: dim,
                height: dim,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            return nil
        }
        ctx.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1.0))
        ctx.fill(CGRect(x: 0, y: 0, width: dim, height: dim))
        ctx.translateBy(x: CGFloat(dim) / 2.0, y: CGFloat(dim) / 2.0)
        ctx.rotate(by: degrees * .pi / 180.0)
        ctx.draw(src, in: CGRect(x: -w / 2.0, y: -h / 2.0, width: w, height: h))
        return ctx.makeImage()
    }

    private func cropCGImage(_ src: CGImage, appKitRect: CGRect, in screenFrame: CGRect) -> (CGImage, CGRect)? {
        let clamped = appKitRect.intersection(screenFrame)
        guard !clamped.isNull, clamped.width >= 32, clamped.height >= 32 else { return nil }
        let cgW = CGFloat(src.width)
        let cgH = CGFloat(src.height)
        let nx0 = (clamped.minX - screenFrame.minX) / screenFrame.width
        let nx1 = (clamped.maxX - screenFrame.minX) / screenFrame.width
        let nyBottom = (clamped.minY - screenFrame.minY) / screenFrame.height
        let nyTop = (clamped.maxY - screenFrame.minY) / screenFrame.height
        let px = max(0, floor(nx0 * cgW))
        let py = max(0, floor((1.0 - nyTop) * cgH))
        let pw = min(cgW - px, ceil((nx1 - nx0) * cgW))
        let ph = min(cgH - py, ceil((nyTop - nyBottom) * cgH))
        guard pw >= 16, ph >= 16,
              let cropped = src.cropping(to: CGRect(x: px, y: py, width: pw, height: ph)) else {
            return nil
        }
        return (cropped, clamped)
    }

    private func detectTextRectsRotated(cgImg: CGImage, screenFrame: CGRect, degrees: CGFloat) -> [CGRect] {
        guard let rotated = rotateCGImage(cgImg, degrees: degrees) else { return [] }
        let req = VNRecognizeTextRequest()
        req.recognitionLevel = .accurate
        req.usesLanguageCorrection = false
        req.recognitionLanguages = ["zh-Hans", "en-US"]
        req.minimumTextHeight = 0.008

        let handler = VNImageRequestHandler(cgImage: rotated, options: [:])
        do {
            try handler.perform([req])
        } catch {
            return []
        }
        guard let obs = req.results, !obs.isEmpty else { return [] }

        let w = CGFloat(cgImg.width)
        let h = CGFloat(cgImg.height)
        let dim = CGFloat(rotated.width)
        let invTheta = -degrees * .pi / 180.0
        let cosT = cos(invTheta)
        let sinT = sin(invTheta)

        return obs.compactMap { o -> CGRect? in
            let b = o.boundingBox
            let corners = [
                CGPoint(x: b.minX, y: b.minY),
                CGPoint(x: b.maxX, y: b.minY),
                CGPoint(x: b.maxX, y: b.maxY),
                CGPoint(x: b.minX, y: b.maxY)
            ]
            var minNX: CGFloat = 1, maxNX: CGFloat = 0
            var minNY: CGFloat = 1, maxNY: CGFloat = 0
            for c in corners {
                let rx = c.x * dim - dim / 2.0
                let ry = c.y * dim - dim / 2.0
                let sx = rx * cosT - ry * sinT + w / 2.0
                let sy = rx * sinT + ry * cosT + h / 2.0
                let nx = max(0, min(1, sx / w))
                let ny = max(0, min(1, sy / h))
                minNX = min(minNX, nx)
                maxNX = max(maxNX, nx)
                minNY = min(minNY, ny)
                maxNY = max(maxNY, ny)
            }
            guard maxNX > minNX && maxNY > minNY else { return nil }
            return CGRect(
                x: screenFrame.minX + minNX * screenFrame.width,
                y: screenFrame.minY + minNY * screenFrame.height,
                width: (maxNX - minNX) * screenFrame.width,
                height: (maxNY - minNY) * screenFrame.height
            ).insetBy(dx: -8, dy: -6)
        }
    }

    private func detectTextRectsInAppKit(cgImg: CGImage, screenFrame: CGRect) -> [CGRect] {
        let req = VNRecognizeTextRequest()
        // .accurate is required for Chinese (zh-Hans) recognition on macOS Vision!
        req.recognitionLevel = .accurate
        req.usesLanguageCorrection = false
        req.recognitionLanguages = ["zh-Hans", "en-US"]
        req.minimumTextHeight = 0.006

        let handler = VNImageRequestHandler(cgImage: cgImg, options: [:])
        do {
            try handler.perform([req])
        } catch {
            return []
        }
        guard let obs = req.results else { return [] }
        // Vision boundingBox is normalized [0,1] with bottom-left origin — same Y direction as AppKit!
        return obs.map { o in
            let b = o.boundingBox
            return CGRect(
                x: screenFrame.minX + b.minX * screenFrame.width,
                y: screenFrame.minY + b.minY * screenFrame.height,
                width: b.width * screenFrame.width,
                height: b.height * screenFrame.height
            ).insetBy(dx: -8, dy: -6)
        }
    }

    private func checkUnderSelfAndEscapeAsync() {
        guard !screenCaptureFailed, CGPreflightScreenCaptureAccess(), let screen = (window.screen ?? NSScreen.main), !isCheckingText else { return }
        let sFrame = screen.frame
        let vFrame = screen.visibleFrame
        let targetDisplayID = displayID(for: screen)
        let winFrame = window.frame
        let winNum = CGWindowID(window.windowNumber)
        let mirrorWinNum = mirrorWindow != nil ? CGWindowID(mirrorWindow.windowNumber) : 0
        let curPetSize = petSize
        isCheckingText = true

        Task {
            defer {
                DispatchQueue.main.async { self.isCheckingText = false }
            }
            let content: SCShareableContent
            do {
                content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
            } catch {
                DispatchQueue.main.async {
                    self.screenCaptureFailed = true
                }
                self.logDebug("SCShareableContent failed, pausing screen capture: \(error.localizedDescription)")
                return
            }
            guard let display = content.displays.first(where: { $0.displayID == targetDisplayID }) ?? content.displays.first else {
                return
            }

            let excluded = content.windows.filter { $0.windowID == winNum || (mirrorWinNum != 0 && $0.windowID == mirrorWinNum) }
            let filter = SCContentFilter(display: display, excludingWindows: excluded)

            let cfg = SCStreamConfiguration()
            cfg.width = Int(display.frame.width)
            cfg.height = Int(display.frame.height)
            cfg.showsCursor = false

            guard let cgImg = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: cfg) else {
                return
            }

            var textRects = self.detectTextRectsInAppKit(cgImg: cgImg, screenFrame: sFrame)

            func overlapArea(at appKitOrigin: NSPoint) -> CGFloat {
                let body = CGRect(
                    x: appKitOrigin.x + winFrame.width / 2 - curPetSize * 0.42,
                    y: appKitOrigin.y + 6,
                    width: curPetSize * 0.84,
                    height: curPetSize * 0.88
                )
                var area: CGFloat = 0
                for tr in textRects {
                    let inter = body.intersection(tr)
                    if !inter.isNull {
                        area += inter.width * inter.height
                    }
                }
                return area
            }

            var curOverlap = overlapArea(at: winFrame.origin)
            // Fallback for diagonal/tilted text (e.g. 45°-65° chart labels): check a small local crop at ±45° first
            if curOverlap <= 30 {
                let petCenter = CGPoint(x: winFrame.midX, y: winFrame.minY + 6 + curPetSize * 0.44)
                let probeRect = CGRect(x: petCenter.x - 160, y: petCenter.y - 160, width: 320, height: 320)
                if let (probeCG, probeAppKit) = self.cropCGImage(cgImg, appKitRect: probeRect, in: sFrame) {
                    let tiltedLocal = self.detectTextRectsRotated(cgImg: probeCG, screenFrame: probeAppKit, degrees: -45)
                        + self.detectTextRectsRotated(cgImg: probeCG, screenFrame: probeAppKit, degrees: 45)
                    if !tiltedLocal.isEmpty {
                        textRects.append(contentsOf: tiltedLocal)
                        curOverlap = overlapArea(at: winFrame.origin)
                        // If tilted text is indeed under the pet, scan a wider 900x900 neighborhood so we don't step onto adjacent tilted labels
                        if curOverlap > 30 {
                            let wideRect = CGRect(x: petCenter.x - 450, y: petCenter.y - 450, width: 900, height: 900)
                            if let (wideCG, wideAppKit) = self.cropCGImage(cgImg, appKitRect: wideRect, in: sFrame) {
                                textRects.append(contentsOf: self.detectTextRectsRotated(cgImg: wideCG, screenFrame: wideAppKit, degrees: -45))
                                textRects.append(contentsOf: self.detectTextRectsRotated(cgImg: wideCG, screenFrame: wideAppKit, degrees: 45))
                            }
                        }
                    }
                }
            }
            guard curOverlap > 30 else { return }

            // Search 2D grid around current position for the nearest spot with ZERO text overlap
            var bestPoint: NSPoint? = nil
            var bestScore: Double = Double.greatestFiniteMagnitude
            let step: CGFloat = 48
            let minX = vFrame.minX
            let maxX = vFrame.maxX - winFrame.width
            let minY = vFrame.minY
            let maxY = vFrame.maxY - winFrame.height

            var y = minY
            while y <= maxY {
                var x = minX
                while x <= maxX {
                    let cand = NSPoint(x: x, y: y)
                    let dist = hypot(x - winFrame.origin.x, y - winFrame.origin.y)
                    if dist >= 40 && dist <= 750 {
                        let ov = overlapArea(at: cand)
                        let score = Double(ov) * 20.0 + Double(dist)
                        if score < bestScore {
                            bestScore = score
                            bestPoint = cand
                        }
                    }
                    x += step
                }
                y += step
            }

            if let target = bestPoint {
                DispatchQueue.main.async {
                    self.escapeTarget = target
                    self.isEscapingText = true
                    self.wanderTarget = nil
                    self.peekEndTime = nil
                    self.skitQueue.removeAll()
                    self.setState(.walk)
                    self.actionEndTime = nil
                    self.nextIdleWalkSwitch = Date().addingTimeInterval(15.0)
                    if Double.random(in: 0..<1) < 0.35, let q = self.escapeQuotes.randomElement(), !q.isEmpty {
                        self.showBubble(q, duration: 2.0)
                    }
                }
            }
        }
    }

    private func checkIfEscapedTextAsync() {
        guard CGPreflightScreenCaptureAccess(), let screen = NSScreen.main else { return }
        let screenH = screen.frame.height
        let winFrame = window.frame
        let winNum = CGWindowID(window.windowNumber)
        let curPetSize = petSize
        isCheckingText = true

        Task {
            defer {
                DispatchQueue.main.async { self.isCheckingText = false }
            }
            guard let content = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true),
                  let display = content.displays.first else {
                return
            }
            let excluded = content.windows.filter { $0.windowID == winNum }
            let filter = SCContentFilter(display: display, excludingWindows: excluded)

            let sampleW: CGFloat = max(48, curPetSize * 0.7)
            let sampleH: CGFloat = max(48, curPetSize * 0.7)
            let sampleY_cg = screenH - (winFrame.minY + 12) - sampleH
            let selfX = winFrame.midX - sampleW / 2

            let selfDense = await self.measureEdgeDensity(filter: filter, rect: CGRect(x: selfX, y: sampleY_cg, width: sampleW, height: sampleH), displayFrame: display.frame)
            if selfDense <= 0.004 {
                DispatchQueue.main.async {
                    self.isEscapingText = false
                    self.state = .idle
                    self.nextIdleWalkSwitch = Date().addingTimeInterval(Double.random(in: 15.0...25.0))
                }
            }
        }
    }

    private func checkTextAheadAsync() {
        guard !screenCaptureFailed, CGPreflightScreenCaptureAccess(), let screen = (window.screen ?? NSScreen.main) else { return }
        let sFrame = screen.frame
        let targetDisplayID = displayID(for: screen)
        let winFrame = window.frame
        let winNum = CGWindowID(window.windowNumber)
        let curDir = direction
        let curPetSize = petSize
        isCheckingText = true

        Task {
            defer {
                DispatchQueue.main.async { self.isCheckingText = false }
            }
            let content: SCShareableContent
            do {
                content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
            } catch {
                DispatchQueue.main.async {
                    self.screenCaptureFailed = true
                }
                self.logDebug("SCShareableContent failed, pausing screen capture: \(error.localizedDescription)")
                return
            }
            guard let display = content.displays.first(where: { $0.displayID == targetDisplayID }) ?? content.displays.first else {
                return
            }

            let aheadBoxAppKit = CGRect(
                x: curDir > 0 ? (winFrame.midX + curPetSize * 0.3) : (winFrame.midX - curPetSize * 0.3 - 80),
                y: winFrame.minY + 8,
                width: 80,
                height: curPetSize * 0.85
            )
            let aheadBoxCG = CGRect(
                x: display.frame.minX + (aheadBoxAppKit.minX - sFrame.minX),
                y: display.frame.minY + (sFrame.height - (aheadBoxAppKit.maxY - sFrame.minY)),
                width: aheadBoxAppKit.width,
                height: aheadBoxAppKit.height
            )
            let hasAppWindowAhead = content.windows.contains { w in
                w.windowID != winNum && w.windowLayer == 0 && w.isOnScreen && w.frame.intersects(aheadBoxCG)
            }
            guard hasAppWindowAhead else { return }

            let excluded = content.windows.filter { $0.windowID == winNum }
            let filter = SCContentFilter(display: display, excludingWindows: excluded)

            let localRect = CGRect(
                x: max(0, min(display.frame.width - 32, aheadBoxCG.minX - display.frame.minX)),
                y: max(0, min(display.frame.height - 32, aheadBoxCG.minY - display.frame.minY)),
                width: min(aheadBoxCG.width, display.frame.width),
                height: min(aheadBoxCG.height, display.frame.height)
            )
            let cfg = SCStreamConfiguration()
            cfg.sourceRect = localRect
            cfg.width = max(32, Int(localRect.width))
            cfg.height = max(32, Int(localRect.height))
            cfg.showsCursor = false

            guard let cgImg = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: cfg) else {
                return
            }
            let textRects = self.detectTextRectsInAppKit(cgImg: cgImg, screenFrame: aheadBoxAppKit)
            if !textRects.isEmpty {
                DispatchQueue.main.async {
                    guard self.state == .walk && !self.isEscapingText else { return }
                    self.direction *= -1
                    self.wanderTarget = nil
                    self.peekEndTime = nil
                    self.petView.faceLeft = self.direction < 0
                }
            }
        }
    }

    private func measureEdgeDensity(filter: SCContentFilter, rect: CGRect, displayFrame: CGRect) async -> Double {
        // Convert global CG rect to display-local coordinates and clamp inside display bounds
        let localRect = CGRect(
            x: max(0, min(displayFrame.width - 16, rect.origin.x - displayFrame.origin.x)),
            y: max(0, min(displayFrame.height - 16, rect.origin.y - displayFrame.origin.y)),
            width: min(rect.width, displayFrame.width),
            height: min(rect.height, displayFrame.height)
        )
        let w = max(16, Int(localRect.width))
        let h = max(16, Int(localRect.height))
        let cfg = SCStreamConfiguration()
        cfg.sourceRect = localRect
        cfg.width = w
        cfg.height = h
        cfg.showsCursor = false

        let cgImg: CGImage
        do {
            cgImg = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: cfg)
        } catch {
            self.logDebug("captureImage error: \(error.localizedDescription)")
            return 0.0
        }

        var gray = [UInt8](repeating: 0, count: w * h)
        let colorSpace = CGColorSpaceCreateDeviceGray()
        guard let ctx = CGContext(
            data: &gray,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else {
            return 0.0
        }
        ctx.draw(cgImg, in: CGRect(x: 0, y: 0, width: w, height: h))

        var edgeCount = 0
        let total = (w - 1) * (h - 1)
        for y in 0..<(h - 1) {
            for x in 0..<(w - 1) {
                let c = Int(gray[y * w + x])
                let r = Int(gray[y * w + x + 1])
                let b = Int(gray[(y + 1) * w + x])
                if abs(c - r) > 15 || abs(c - b) > 15 {
                    edgeCount += 1
                }
            }
        }
        return Double(edgeCount) / Double(max(1, total))
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
