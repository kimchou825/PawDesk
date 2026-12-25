import Cocoa
import ApplicationServices
import ScreenCaptureKit
import Vision
import IOKit.ps
import Darwin
import EventKit

struct SkinEyeConfig: Codable {
    var left: [Double]?      // [cx, cy, maxRX, maxRY] on 256x256 canvas
    var right: [Double]?     // [cx, cy, maxRX, maxRY] on 256x256 canvas
    var pupilSize: [Double]? // [w, h] on 256x256 canvas
    var leftClip: [Double]?  // Optional [x, y, w, h] sclera clip rect on 256x256 canvas (top-left origin)
    var rightClip: [Double]? // Optional [x, y, w, h] sclera clip rect on 256x256 canvas (top-left origin)
    var pupilColor: String?  // Optional: "dark" (default) | "white" (for inverted white-dot anime eyes)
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
    var typePrefix: String?          // Optional custom typing frame prefix (default "type", up to 4 frames)
    var rageTypePrefix: String?
    var rageComboThreshold: Int?     // Optional combo threshold to ignite rage typing (default 100)
    var rageComboQuote: String?      // Optional custom bubble quote when hitting rage combo
    var typingParticles: [String]?   // Optional floating symbols while typing (e.g. ["♪", "♫"])
    var rageTypingParticles: [String]? // Optional floating symbols during rage typing (e.g. ["🔥", "♫", "⚡"])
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
    // Optional system-status linkage (falls back to id "tired" / "heat" when omitted)
    var lowBatteryActionId: String?   // Played when battery < 20% and unplugged
    var highCpuActionId: String?      // Played when CPU stays high / thermal pressure rises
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

    var checksTextUnderPet: Bool {
        self == .idle || self == .typing || self == .peek
    }
}

enum ActivityLevel: String, CaseIterable {
    case still = "still"
    case quiet = "quiet"
    case normal = "normal"
    case lively = "lively"

    var title: String {
        switch self {
        case .still: return "原地静默"
        case .quiet: return "安静陪伴"
        case .normal: return "正常活泼"
        case .lively: return "戏精整活"
        }
    }

    var isCalm: Bool { self == .still || self == .quiet }

    var idleWaitRange: ClosedRange<Double>? {
        switch self {
        case .still: return nil
        case .quiet: return 90...180
        case .normal: return 30...60
        case .lively: return 8...15
        }
    }

    var menuTitle: String {
        guard let range = idleWaitRange else { return "\(title) · 仅眨眼" }
        let interval = "\(Int(range.lowerBound))–\(Int(range.upperBound)) 秒"
        return "\(title) · 每 \(interval)\(self == .quiet ? "走几步" : "活动一次")"
    }

    var idleMotion: CGFloat {
        switch self {
        case .still: return 0
        case .quiet: return 0.2
        case .normal: return 0.6
        case .lively: return 1
        }
    }

    var wanderDistance: (horizontal: ClosedRange<CGFloat>, vertical: CGFloat) {
        switch self {
        case .still: return (0...0, 0)
        case .quiet: return (36...80, 16)
        case .normal: return (100...210, 75)
        case .lively: return (180...380, 165)
        }
    }

    enum IdleAction { case wander, peek, skit, special }

    func idleAction(roll: Double) -> IdleAction? {
        switch self {
        case .still: return nil
        case .quiet: return .wander
        case .normal:
            if roll < 0.70 { return .wander }
            if roll < 0.78 { return .peek }
            return .special
        case .lively:
            if roll < 0.40 { return .wander }
            if roll < 0.55 { return .peek }
            if roll < 0.80 { return .skit }
            return .special
        }
    }
}

struct PetTextLayout {
    let window: CGRect
    let size: CGFloat
    let peekRight: Bool?

    // The tilted head is clipped at the edge of the panel, far from its center.
    var body: CGRect {
        if let right = peekRight {
            let width = size * 0.72
            return CGRect(x: right ? window.maxX - width : window.minX,
                          y: window.minY + 6, width: width, height: size)
        }
        return CGRect(x: window.midX - size * 0.42, y: window.minY + 6,
                      width: size * 0.84, height: size * 0.88)
    }

    func overlap(_ text: [CGRect], at origin: CGPoint) -> CGFloat {
        let bounds = body.offsetBy(dx: origin.x - window.minX, dy: origin.y - window.minY)
        var area: CGFloat = 0
        for rect in text where bounds.intersects(rect) {
            let intersection = bounds.intersection(rect)
            area += intersection.width * intersection.height
        }
        return area
    }

    func nearestClearOrigin(in visible: CGRect, avoiding text: [CGRect]) -> CGPoint? {
        let local = body.offsetBy(dx: -window.minX, dy: -window.minY)
        let low = visible.minY + (peekRight == nil ? 10 : 12)
        let high = visible.maxY - window.height - (peekRight == nil ? 0 : 12)
        let rows = text.sorted { $0.minY < $1.minY }

        // The closest clear column is either here or flush with a text boundary.
        var columns: Set<CGFloat> = [window.minX]
        if peekRight == nil {
            columns.insert(visible.minX)
            columns.insert(visible.maxX - window.width)
            for line in rows {
                columns.insert(floor(line.minX - local.maxX))
                columns.insert(ceil(line.maxX - local.minX))
            }
        }

        var best: CGPoint?
        var nearest: CGFloat = peekRight == nil ? 750 : .infinity
        let ordered = columns.sorted { abs($0 - window.minX) < abs($1 - window.minX) }
        for x in ordered {
            if abs(x - window.minX) > nearest { break }
            guard x >= visible.minX, x + window.width <= visible.maxX else { continue }
            var bottom = low
            func considerGap(upTo top: CGFloat) {
                guard bottom <= top else { return }
                let y = min(top, max(bottom, window.minY))
                let distance = hypot(x - window.minX, y - window.minY)
                if distance <= nearest {
                    nearest = distance
                    best = CGPoint(x: x, y: y)
                }
            }
            // Scan the gaps between lines crossing this column, including above the last line.
            for line in rows where x + local.maxX > line.minX && x + local.minX < line.maxX {
                considerGap(upTo: min(high, floor(line.minY - local.maxY)))
                bottom = max(bottom, ceil(line.maxY - local.minY))
                if bottom > high { break }
            }
            considerGap(upTo: high)
        }
        return best
    }
}

struct FloatingParticle {
    var symbol: String
    var normX: CGFloat   // 0..1 relative to imgRect width
    var normY: CGFloat   // 0..1 relative to imgRect height
    var vx: CGFloat      // pts/sec
    var vy: CGFloat      // pts/sec
    var swayPhase: Double
    var age: Double
    var maxAge: Double
    var color: NSColor
    var fontSize: CGFloat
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
    var rageComboCount: Int = 0 // >= rageComboThreshold triggers flaming rage-typing badge
    var rageComboThreshold: Int = 100
    var particles: [FloatingParticle] = []
    // Cross-screen mirror rendering support (draws the clipped half on the adjacent monitor)
    var virtualBoundsSize: NSSize? = nil
    var virtualWinOrigin: NSPoint? = nil
    var renderOffset: NSPoint = .zero
    private var warpPixelCache: [ObjectIdentifier: (w: Int, h: Int, data: [UInt8])] = [:]
    private var warpOutBuffer: [UInt8] = []
    private let particleShadow: NSShadow = {
        let s = NSShadow()
        s.shadowBlurRadius = 2.0
        s.shadowOffset = NSSize(width: 0, height: -0.8)
        return s
    }()
    private var particleFontCache: [Int: NSFont] = [:]

    struct RenderFingerprint: Equatable {
        let imageId: ObjectIdentifier?
        let faceLeft: Bool
        let bobQ: Int
        let tiltQ: Int
        let shakeQ: Int
        let shiftQ: Int
        let scaleXQ: Int
        let scaleYQ: Int
        let topBendXQ: Int
        let topStretchYQ: Int
        let trackEyes: Bool
        let mouseXQ: Int
        let mouseYQ: Int
        let isTyping: Bool
        let typingHand: Int
        let rageComboCount: Int
        let bubbleText: String?
        let bubbleAlphaQ: Int
        let bubbleLiftQ: Int
        let reminderText: String?
        let particleCount: Int
    }

    func renderFingerprint() -> RenderFingerprint {
        let activeBubble = (bubbleText != nil && bubbleAlpha > 0.02) ? bubbleText : nil
        return RenderFingerprint(
            imageId: currentImage.map { ObjectIdentifier($0) },
            faceLeft: faceLeft,
            bobQ: Int((bobOffset * 4.0).rounded()),
            tiltQ: Int((tiltAngle * 10.0).rounded()),
            shakeQ: Int((shakeOffsetX * 4.0).rounded()),
            shiftQ: Int((horizontalShift * 4.0).rounded()),
            scaleXQ: Int((scaleX * 500.0).rounded()),
            scaleYQ: Int((scaleY * 500.0).rounded()),
            topBendXQ: Int((topBendX * 4.0).rounded()),
            topStretchYQ: Int((topStretchY * 4.0).rounded()),
            trackEyes: trackEyes,
            mouseXQ: trackEyes ? Int((mouseScreenPos.x * 0.5).rounded()) : 0,
            mouseYQ: trackEyes ? Int((mouseScreenPos.y * 0.5).rounded()) : 0,
            isTyping: isTyping,
            typingHand: isTyping ? typingHand : 0,
            rageComboCount: rageComboCount >= rageComboThreshold ? rageComboCount : 0,
            bubbleText: activeBubble,
            bubbleAlphaQ: activeBubble != nil ? Int((bubbleAlpha * 50.0).rounded()) : 0,
            bubbleLiftQ: activeBubble != nil ? Int((bubbleLiftY * 2.0).rounded()) : 0,
            reminderText: reminderText,
            particleCount: particles.count
        )
    }

    override var isFlipped: Bool { false }

    func clearWarpCache() {
        warpPixelCache.removeAll()
        warpOutBuffer.removeAll(keepingCapacity: false)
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

        if !particles.isEmpty {
            drawFloatingParticles(near: imgRect)
        }

        if rageComboCount >= rageComboThreshold {
            drawRageComboBadge(count: rageComboCount, near: imgRect, in: drawBounds)
        }

        if let rem = reminderText, !rem.isEmpty {
            drawSpeechBubble(text: rem, in: drawBounds, alpha: 1.0, liftY: 0)
        } else if let text = bubbleText, !text.isEmpty, bubbleAlpha > 0.02 {
            drawSpeechBubble(text: text, in: drawBounds, alpha: bubbleAlpha, liftY: bubbleLiftY)
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    private func drawFloatingParticles(near imgRect: NSRect) {
        for p in particles {
            let progress = max(0.0, min(1.0, p.age / max(0.05, p.maxAge)))
            let fadeIn = min(1.0, progress / 0.16)
            let fadeOut = progress > 0.58 ? max(0.0, (1.0 - progress) / 0.42) : 1.0
            let alpha = CGFloat(fadeIn * fadeOut)
            if alpha <= 0.02 { continue }

            let sway = CGFloat(sin(p.age * 5.2 + p.swayPhase) * 4.5)
            let px = imgRect.minX + p.normX * imgRect.width + p.vx * CGFloat(p.age) + sway
            let py = imgRect.minY + p.normY * imgRect.height + p.vy * CGFloat(p.age)
            particleShadow.shadowColor = NSColor.black.withAlphaComponent(0.35 * alpha)
            let fontKey = Int((p.fontSize * 2.0).rounded())
            let font = particleFontCache[fontKey] ?? {
                let f = NSFont.systemFont(ofSize: p.fontSize, weight: .bold)
                particleFontCache[fontKey] = f
                return f
            }()
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: p.color.withAlphaComponent(alpha),
                .shadow: particleShadow
            ]
            let s = NSAttributedString(string: p.symbol, attributes: attrs)
            let sz = s.size()
            s.draw(at: NSPoint(x: px - sz.width / 2, y: py - sz.height / 2))
        }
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
        let splitRow = Int(Float(h) * 0.46) // Top 46% is the wispy flame; lower 54% (face & arms) stays 100% untouched
        let bendPx = max(-Float(w) * 0.34, min(Float(w) * 0.34, Float(localBendX) * Float(w) / Float(max(1.0, imgRect.width))))
        let stretchPx = Float(topStretchY) * Float(h) / Float(max(1.0, imgRect.height))
        let vScale = max(0.75, min(1.35, 1.0 + stretchPx / Float(max(1, splitRow))))
        let invVScale: Float = 1.0 / vScale
        let splitRowF = Float(splitRow)
        let rowBytes = w * 4
        let totalBytes = src.data.count

        if warpOutBuffer.count != totalBytes {
            warpOutBuffer = [UInt8](repeating: 0, count: totalBytes)
        }
        src.data.withUnsafeBufferPointer { sBuf in
            warpOutBuffer.withUnsafeMutableBufferPointer { dBuf in
                guard let sBase = sBuf.baseAddress, let dBase = dBuf.baseAddress else { return }
                let lowerOffset = splitRow * rowBytes
                let lowerCount = totalBytes - lowerOffset
                if lowerCount > 0 {
                    memcpy(dBase.advanced(by: lowerOffset), sBase.advanced(by: lowerOffset), lowerCount)
                }
                for y in 0..<splitRow {
                    let u = Float(splitRow - y) / splitRowF
                    let srcYF = splitRowF - Float(splitRow - y) * invVScale
                    let sy0 = Int(floorf(srcYF))
                    let fy = srcYF - Float(sy0)
                    let oneMinusFy = 1.0 - fy
                    let shiftX = bendPx * powf(u, 1.65)
                    let rowOff = y * rowBytes
                    if sy0 < -1 || sy0 >= h {
                        memset(dBase.advanced(by: rowOff), 0, rowBytes)
                        continue
                    }
                    let sy0Valid = (sy0 >= 0)
                    let sy1Valid = (sy0 + 1 < h)
                    let r0Off = sy0Valid ? (sy0 * rowBytes) : 0
                    let r1Off = sy1Valid ? ((sy0 + 1) * rowBytes) : 0
                    for x in 0..<w {
                        let srcXF = Float(x) - shiftX
                        let sx0 = Int(floorf(srcXF))
                        let dst = rowOff + x * 4
                        if sx0 < -1 || sx0 >= w {
                            dBase[dst] = 0; dBase[dst + 1] = 0; dBase[dst + 2] = 0; dBase[dst + 3] = 0
                            continue
                        }
                        let fx = srcXF - Float(sx0)
                        let oneMinusFx = 1.0 - fx
                        let w00 = oneMinusFx * oneMinusFy
                        let w10 = fx * oneMinusFy
                        let w01 = oneMinusFx * fy
                        let w11 = fx * fy
                        let sx0Valid = (sx0 >= 0)
                        let sx1Valid = (sx0 + 1 < w)
                        let c0 = sx0 * 4
                        let c1 = c0 + 4
                        let p00 = (sy0Valid && sx0Valid) ? (r0Off + c0) : -1
                        let p10 = (sy0Valid && sx1Valid) ? (r0Off + c1) : -1
                        let p01 = (sy1Valid && sx0Valid) ? (r1Off + c0) : -1
                        let p11 = (sy1Valid && sx1Valid) ? (r1Off + c1) : -1
                        for c in 0..<4 {
                            var v: Float = 0.5
                            if p00 >= 0 { v += Float(sBase[p00 + c]) * w00 }
                            if p10 >= 0 { v += Float(sBase[p10 + c]) * w10 }
                            if p01 >= 0 { v += Float(sBase[p01 + c]) * w01 }
                            if p11 >= 0 { v += Float(sBase[p11 + c]) * w11 }
                            dBase[dst + c] = UInt8(min(255, max(0, Int(v))))
                        }
                    }
                }
            }
        }
        let cs = CGColorSpaceCreateDeviceRGB()
        let info = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        if let provider = CGDataProvider(data: Data(warpOutBuffer) as CFData),
           let warped = CGImage(
            width: w, height: h,
            bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: rowBytes,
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

        if eyeConfig?.pupilColor?.lowercased() == "white" {
            NSColor.white.setFill()
        } else {
            NSColor(calibratedRed: 0.10, green: 0.09, blue: 0.09, alpha: 1.0).setFill()
        }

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

class PetWindow: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Lightweight battery + CPU sampler. All IOKit / host_statistics work stays off the main thread.
struct SystemStatusSample {
    var hasBattery: Bool
    var batteryPercent: Double?   // 0...100 when hasBattery
    var isPluggedIn: Bool         // AC power or actively charging
    var cpuPercent: Double        // 0...100 total CPU busy
    var thermalSerious: Bool      // ProcessInfo.thermalState >= .serious
    var thermalState: ProcessInfo.ThermalState
}

final class SystemStatusMonitor {
    /// Poll interval — keep it light so we never contend with the 60fps pet loop.
    static let pollInterval: TimeInterval = 2.5
    /// Enter high-CPU after this many consecutive above-threshold samples.
    static let cpuEnterHits = 3          // ≈ 7.5s sustained
    /// Leave high-CPU after this many consecutive below-exit samples.
    static let cpuExitHits = 2           // ≈ 5s
    static let cpuEnterThreshold = 75.0
    static let cpuExitThreshold = 55.0
    static let batteryEnterPercent = 20.0
    static let batteryExitPercent = 25.0

    private let queue = DispatchQueue(label: "com.pawdesk.sysstatus", qos: .utility)
    private var timer: DispatchSourceTimer?
    private var prevCPU: host_cpu_load_info?
    private var highCpuHitCount = 0
    private var lowCpuHitCount = 0
    private(set) var highCpuActive = false
    private(set) var lowBatteryActive = false

    var onUpdate: ((SystemStatusSample, Bool, Bool) -> Void)?
    // callback args: sample, lowBatteryActive, highCpuActive

    func start() {
        queue.async { [weak self] in
            self?.armTimer()
            self?.tick()
        }
    }

    func stop() {
        queue.async { [weak self] in
            self?.timer?.cancel()
            self?.timer = nil
        }
    }

    func refreshNow() {
        queue.async { [weak self] in
            self?.tick()
        }
    }

    private func armTimer() {
        timer?.cancel()
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now() + Self.pollInterval, repeating: Self.pollInterval, leeway: .milliseconds(400))
        t.setEventHandler { [weak self] in self?.tick() }
        t.resume()
        timer = t
    }

    private func tick() {
        let sample = Self.readSample(previous: &prevCPU)
        updateHysteresis(with: sample)
        let lowBatt = lowBatteryActive
        let highCPU = highCpuActive
        DispatchQueue.main.async { [weak self] in
            self?.onUpdate?(sample, lowBatt, highCPU)
        }
    }

    private func updateHysteresis(with sample: SystemStatusSample) {
        // Battery: silent on desktops with no internal battery.
        if sample.hasBattery, let pct = sample.batteryPercent {
            if !sample.isPluggedIn && pct < Self.batteryEnterPercent {
                lowBatteryActive = true
            } else if sample.isPluggedIn || pct >= Self.batteryExitPercent {
                lowBatteryActive = false
            }
        } else {
            lowBatteryActive = false
        }

        // CPU / thermal
        let cpuHot = sample.cpuPercent >= Self.cpuEnterThreshold || sample.thermalSerious
        let cpuCool = sample.cpuPercent < Self.cpuExitThreshold && !sample.thermalSerious
        if cpuHot {
            highCpuHitCount = min(Self.cpuEnterHits, highCpuHitCount + 1)
            lowCpuHitCount = 0
            if highCpuHitCount >= Self.cpuEnterHits {
                highCpuActive = true
            }
        } else if cpuCool {
            lowCpuHitCount = min(Self.cpuExitHits, lowCpuHitCount + 1)
            highCpuHitCount = 0
            if lowCpuHitCount >= Self.cpuExitHits {
                highCpuActive = false
            }
        } else {
            // Between enter/exit thresholds: hold current state, decay counters slowly.
            highCpuHitCount = max(0, highCpuHitCount - 1)
            lowCpuHitCount = max(0, lowCpuHitCount - 1)
        }
    }

    private static func readSample(previous: inout host_cpu_load_info?) -> SystemStatusSample {
        let (hasBatt, pct, plugged) = readBattery()
        let cpu = readCPUPercent(previous: &previous)
        let thermal = ProcessInfo.processInfo.thermalState
        let serious = (thermal == .serious || thermal == .critical)
        return SystemStatusSample(
            hasBattery: hasBatt,
            batteryPercent: pct,
            isPluggedIn: plugged,
            cpuPercent: cpu,
            thermalSerious: serious,
            thermalState: thermal
        )
    }

    private static func readBattery() -> (Bool, Double?, Bool) {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else {
            return (false, nil, false)
        }
        guard let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef], !list.isEmpty else {
            return (false, nil, false)
        }
        for src in list {
            guard let desc = IOPSGetPowerSourceDescription(info, src)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }
            let type = desc[kIOPSTypeKey] as? String
            // Prefer the internal battery; skip UPS / other sources.
            if let type = type, type != kIOPSInternalBatteryType {
                continue
            }
            let curNum = desc[kIOPSCurrentCapacityKey] as? NSNumber
            let maxNum = desc[kIOPSMaxCapacityKey] as? NSNumber
            guard let cur = curNum?.doubleValue else { continue }
            let maxV = maxNum?.doubleValue ?? 100.0
            let percent = maxV > 0 ? min(100.0, max(0.0, cur / maxV * 100.0)) : cur
            let charging = (desc[kIOPSIsChargingKey] as? Bool) ?? false
            let state = desc[kIOPSPowerSourceStateKey] as? String
            let onAC = (state == kIOPSACPowerValue)
            return (true, percent, charging || onAC)
        }
        return (false, nil, false)
    }

    private static func readCPUPercent(previous: inout host_cpu_load_info?) -> Double {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size)
        let kr = withUnsafeMutablePointer(to: &info) { ptr -> kern_return_t in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, intPtr, &count)
            }
        }
        guard kr == KERN_SUCCESS else { return 0 }
        defer { previous = info }
        guard let prev = previous else { return 0 }
        let user = Double(info.cpu_ticks.0 &- prev.cpu_ticks.0)
        let system = Double(info.cpu_ticks.1 &- prev.cpu_ticks.1)
        let idle = Double(info.cpu_ticks.2 &- prev.cpu_ticks.2)
        let nice = Double(info.cpu_ticks.3 &- prev.cpu_ticks.3)
        let total = user + system + idle + nice
        guard total > 0 else { return 0 }
        return min(100.0, max(0.0, (user + system + nice) / total * 100.0))
    }
}

struct UpcomingMeeting: Equatable {
    let key: String
    let title: String
    let startDate: Date
    let location: String?
    let url: URL?
}

final class CalendarMeetingMonitor {
    private let store = EKEventStore()
    private var timer: Timer?
    private var remindedKeys: Set<String> = []
    private var isEnabled: Bool = false
    private(set) var upcomingMeetings: [UpcomingMeeting] = []
    var leadMinutes: Int = 3
    var onMeetingDue: ((UpcomingMeeting, Int) -> Void)?
    var onMeetingsUpdated: (() -> Void)?

    var isAuthorized: Bool {
        let status = EKEventStore.authorizationStatus(for: .event)
        if #available(macOS 14.0, *) {
            return status == .fullAccess
        } else {
            return status == .authorized
        }
    }

    var isDeniedOrRestricted: Bool {
        let status = EKEventStore.authorizationStatus(for: .event)
        return status == .denied || status == .restricted
    }

    func requestAccess(completion: @escaping (Bool) -> Void) {
        if isAuthorized {
            DispatchQueue.main.async { completion(true) }
            return
        }
        if #available(macOS 14.0, *) {
            store.requestFullAccessToEvents { granted, _ in
                DispatchQueue.main.async { completion(granted) }
            }
        } else {
            store.requestAccess(to: .event) { granted, _ in
                DispatchQueue.main.async { completion(granted) }
            }
        }
    }

    func start(enabled: Bool, leadMinutes: Int) {
        self.isEnabled = enabled
        self.leadMinutes = max(1, leadMinutes)
        NotificationCenter.default.removeObserver(self, name: .EKEventStoreChanged, object: store)
        NotificationCenter.default.addObserver(self, selector: #selector(onStoreChanged), name: .EKEventStoreChanged, object: store)
        timer?.invalidate()
        timer = nil
        guard enabled else {
            upcomingMeetings = []
            return
        }
        if isAuthorized {
            refreshNow()
        }
        let t = Timer(timeInterval: 20.0, repeats: true) { [weak self] _ in
            self?.refreshNow()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() {
        isEnabled = false
        timer?.invalidate()
        timer = nil
    }

    @objc private func onStoreChanged() {
        DispatchQueue.main.async { [weak self] in
            self?.refreshNow()
        }
    }

    func refreshNow() {
        guard isEnabled, isAuthorized else {
            upcomingMeetings = []
            return
        }
        let now = Date()
        let end = now.addingTimeInterval(24 * 3600)
        let pred = store.predicateForEvents(withStart: now.addingTimeInterval(-60), end: end, calendars: nil)
        let rawEvents = store.events(matching: pred)

        var list: [UpcomingMeeting] = []
        for ev in rawEvents {
            guard !ev.isAllDay, ev.status != .canceled else { continue }
            guard let startDate = ev.startDate, startDate > now else { continue }
            if let attendees = ev.attendees,
               attendees.contains(where: { $0.isCurrentUser && $0.participantStatus == .declined }) {
                continue
            }
            let title = (ev.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let displayTitle = title.isEmpty ? "日程会议" : title
            let idPart = ev.eventIdentifier ?? displayTitle
            let key = "\(idPart)_\(Int(startDate.timeIntervalSince1970))"
            let loc = ev.location?.trimmingCharacters(in: .whitespacesAndNewlines)
            let meetingURL = ev.url ?? extractURL(from: ev.notes) ?? extractURL(from: loc)
            list.append(UpcomingMeeting(
                key: key,
                title: displayTitle,
                startDate: startDate,
                location: (loc?.isEmpty == false) ? loc : nil,
                url: meetingURL
            ))
        }
        list.sort { $0.startDate < $1.startDate }
        upcomingMeetings = list
        onMeetingsUpdated?()

        // Trigger reminder when a meeting is within leadMinutes (e.g., 3 minutes before start)
        let leadSec = TimeInterval(leadMinutes * 60)
        for m in list {
            let remaining = m.startDate.timeIntervalSince(now)
            if remaining > 0 && remaining <= leadSec + 15 && !remindedKeys.contains(m.key) {
                remindedKeys.insert(m.key)
                let minsLeft = max(1, Int(ceil(remaining / 60.0)))
                onMeetingDue?(m, minsLeft)
                break
            }
        }
        // Prune old reminded keys
        if remindedKeys.count > 200 {
            let validKeys = Set(list.map { $0.key })
            remindedKeys = remindedKeys.intersection(validKeys)
        }
    }

    private func extractURL(from text: String?) -> URL? {
        guard let text, !text.isEmpty,
              let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }
        let range = NSRange(text.startIndex..., in: text)
        return detector.firstMatch(in: text, options: [], range: range)?.url
    }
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
    var autoWalk: Bool = (UserDefaults.standard.object(forKey: "autoWalk") as? Bool) ?? true
    var avoidText: Bool = (UserDefaults.standard.object(forKey: "avoidTextEnabled") as? Bool) ?? true
    var screenCaptureFailed: Bool = false
    var followMouseScreen: Bool = (UserDefaults.standard.object(forKey: "followMouseScreen") as? Bool) ?? true
    var hideInScreenShare: Bool = (UserDefaults.standard.object(forKey: "hideInScreenShareEnabled") as? Bool) ?? true
    var hideInFullscreen: Bool = (UserDefaults.standard.object(forKey: "hideInFullscreenEnabled") as? Bool) ?? false
    var isHiddenForFullscreen: Bool = false
    var lastFullscreenCheckTime: Date = .distantPast
    private var lastVisibilityWatchdogTime: Date = .distantPast
    private let fullscreenCheckQueue = DispatchQueue(label: "com.pawdesk.fullscreen", qos: .utility)
    private var isCheckingFullscreen: Bool = false
    private var lastWindowIgnoresMouse: Bool? = nil
    private var lastPetRenderFingerprint: PetView.RenderFingerprint? = nil
    private var visualFrameCounter: Int = 0
    var activityLevel: ActivityLevel = ActivityLevel(rawValue: UserDefaults.standard.string(forKey: "activityLevel") ?? "") ?? .normal
    var mouseOtherScreenSince: Date? = nil
    var lastTextCheckTime: Date = .distantPast
    var isCheckingText: Bool = false
    // AppKit snaps window origins to pixels. Keep fractional progress between animation ticks.
    private var textWalkPosition: NSPoint?
    private var isEscapingText: Bool { textWalkPosition != nil }
    private let walkStep: CGFloat = 1.4
    var walkTarget: NSPoint? = nil
    var walkWaypoints: [NSPoint] = []
    var wanderTarget: NSPoint? = nil
    var wanderStartDist: CGFloat = 1.0
    var peekOnRightEdge: Bool = true
    var peekEndTime: Date? = nil
    var isDockedAtEdge: Bool = false
    var wasPeekingAtMouseDown: Bool = false
    var wasTossedByUser: Bool = false
    var autoNapWakeTime: Date? = nil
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
    var lastObservedKeyDownCounter: UInt32 = 0
    var hasInitializedKeyDownCounter: Bool = false
    var keyPollFrameCounter: Int = 0
    var nextIdleWalkSwitch: Date = .distantFuture
    var lastTypingFrameTime: Date = .distantPast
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
    var activeRageThreshold: Int = 100
    var activeRageQuote: String = "🔥 100 连击！键盘冒火啦！"
    var activeTypingParticles: [String] = []
    var activeRageParticles: [String] = []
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
    private var typeFrameIndex: Int = 0
    private var rageFrameIndex: Int = 0
    private var typingParticleCounter: Int = 0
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
    let aiMonitor = AIAgentMonitor()
    private var aiMonitorPanelController: AIMonitorPanelController?
    let systemStatusMonitor = SystemStatusMonitor()
    private var latestSystemStatus: SystemStatusSample? = nil
    private var activeLowBatteryActionId: String? = "tired"
    private var activeHighCpuActionId: String? = "heat"
    private var systemLowBatteryActive = false
    private var systemHighCpuActive = false
    private var lastBatteryBubbleTime: Date = .distantPast
    private var lastCpuBubbleTime: Date = .distantPast
    private var lastSystemStatusActionTime: Date = .distantPast
    private let systemStatusBubbleCooldown: TimeInterval = 90.0
    private let systemStatusActionCooldown: TimeInterval = 8.0

    // Calendar (EventKit) meeting countdown reminder
    private let calendarMonitor = CalendarMeetingMonitor()
    private var calendarReminderEnabled: Bool = (UserDefaults.standard.object(forKey: "calendarReminderEnabled") as? Bool) ?? true
    private var calendarLeadMinutes: Int {
        get {
            let v = UserDefaults.standard.integer(forKey: "calendarLeadMinutes")
            return [1, 3, 5, 10].contains(v) ? v : 3
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "calendarLeadMinutes")
        }
    }
    private var meetingBannerPanel: NSPanel?
    private var meetingBannerURL: URL?
    private var meetingBannerDismissWork: DispatchWorkItem?

    var currentVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)
            ?? (Bundle.main.infoDictionary?["CFBundleVersion"] as? String)
            ?? "1.0"
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        terminateExistingInstances()
        loadDailyStats()
        lastObservedMousePos = NSEvent.mouseLocation
        discoverSkins()
        let savedSkin = UserDefaults.standard.string(forKey: "selectedSkinID") ?? "kunkun"
        loadAssets(skinID: savedSkin)
        setupWindow()
        petView.eyeConfig = availableSkins.first(where: { $0.id == currentSkinID })?.config?.eyes
        petView.rageComboThreshold = activeRageThreshold
        setupStatusBar()
        setupKeyboardMonitor()
        setupAIMonitor()
        setupCalendarMonitor()
        setupSystemStatusMonitor()
        startLoop()
        playLaunchGreeting(duration: 3.0)
        // Silent background update check 3 seconds after launch
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
            self?.checkForUpdates(manual: false)
        }
    }

    /// Prevent multiple PawDesk / legacy KunKunPet versions from running simultaneously on the user's Mac.
    private func terminateExistingInstances() {
        let myPID = ProcessInfo.processInfo.processIdentifier
        let legacyBundleIDs: Set<String> = ["com.local.pawdesk", "com.local.kunkunpet"]
        let legacyExecNames: Set<String> = ["PawDesk", "KunKunPet"]
        let others = NSWorkspace.shared.runningApplications.filter { app in
            guard app.processIdentifier != myPID else { return false }
            if let bid = app.bundleIdentifier, legacyBundleIDs.contains(bid) { return true }
            if let execName = app.executableURL?.lastPathComponent, legacyExecNames.contains(execName) { return true }
            return false
        }
        guard !others.isEmpty else { return }
        for app in others {
            app.terminate()
        }
        let deadline = Date().addingTimeInterval(0.45)
        while Date() < deadline && others.contains(where: { !$0.isTerminated }) {
            Thread.sleep(forTimeInterval: 0.05)
        }
        for app in others where !app.isTerminated {
            app.forceTerminate()
        }
    }

    private func logDebug(_ msg: String) {
        let line = "\(Date()): \(msg)\n"
        guard let data = line.data(using: .utf8) else { return }
        let fm = FileManager.default
        let logDir = AIAgentMonitor.appSupportDir
        try? fm.createDirectory(atPath: logDir, withIntermediateDirectories: true)
        let url = URL(fileURLWithPath: logDir + "/pawdesk.log")
        if fm.fileExists(atPath: url.path),
           let attrs = try? fm.attributesOfItem(atPath: url.path),
           let sz = (attrs[.size] as? NSNumber)?.uint64Value,
           sz > 131_072 {
            try? data.write(to: url, options: .atomic)
            return
        }
        if fm.fileExists(atPath: url.path),
           let fh = try? FileHandle(forWritingTo: url) {
            fh.seekToEndOfFile()
            fh.write(data)
            fh.closeFile()
        } else {
            try? data.write(to: url, options: .atomic)
        }
    }

    private func setupKeyboardMonitor() {
        let screenOK = CGPreflightScreenCaptureAccess()
        // Use the read-only system keyDown counter instead of CGEventTap so global typing sync
        // works out-of-the-box without requiring macOS Input Monitoring / Accessibility permissions
        // (and therefore never loses keyboard sync after app updates regardless of code signing).
        lastObservedKeyDownCounter = CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown)
        hasInitializedKeyDownCounter = true
        keyPollFrameCounter = 0
        logDebug("start: permissionless keyDownCounter=\(lastObservedKeyDownCounter), screenOK=\(screenOK)")
    }

    private func pollKeyboardCounter(now: Date) {
        let current = CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown)
        guard hasInitializedKeyDownCounter else {
            lastObservedKeyDownCounter = current
            hasInitializedKeyDownCounter = true
            return
        }
        guard current != lastObservedKeyDownCounter else { return }
        let rawDelta = current &- lastObservedKeyDownCounter
        lastObservedKeyDownCounter = current
        // Guard against counter resets (e.g., WindowServer restart / wake jump) while allowing real typing bursts
        guard rawDelta > 0 && rawDelta <= 64 else { return }
        onUserKeyPress(count: Int(rawDelta), now: now)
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

    private func scheduleNextIdleSwitch() {
        guard autoWalk, let range = activityLevel.idleWaitRange else {
            nextIdleWalkSwitch = .distantFuture
            return
        }
        nextIdleWalkSwitch = Date().addingTimeInterval(Double.random(in: range))
    }

    private func setState(_ newState: PetState, springPop: Bool = true) {
        if state != newState {
            let prev = state
            if prev == .walk || prev == .peek {
                textWalkPosition = nil
                walkTarget = nil
                walkWaypoints.removeAll()
                if prev == .walk { wanderTarget = nil }
            }
            if prev == .peek {
                isDockedAtEdge = false
                peekEndTime = nil
            }
            if !newState.checksTextUnderPet || prev == .peek || newState == .peek {
                petView?.alphaValue = 1
            }
            state = newState
            stateStartTick = tick
            if newState == .peek { lastTextCheckTime = .distantPast }
            if springPop && !activityLevel.isCalm && prev != .typing && newState != .typing {
                triggerSpringImpulse(sx: -0.07, sy: 0.09)
            }
        }
    }

    private static let dayFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.calendar = Calendar(identifier: .gregorian)
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt
    }()

    private func currentDayString(for date: Date = Date()) -> String {
        return Self.dayFormatter.string(from: date)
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
        aiMonitor.stop()
        systemStatusMonitor.stop()
    }

    private func onUserKeyPress(count: Int = 1, now: Date = Date()) {
        let presses = max(1, count)
        let wasSleeping = (state == .sleep)
        rolloverDailyStatsIfNeeded(at: now)
        lastActivityTime = now
        lastHumanActivityTime = now
        autoNapWakeTime = nil

        // Daily keystroke count, sliding-window peak WPM (5 chars = 1 word), and combo
        todayKeyCount += presses
        wpmKeyTimes = wpmKeyTimes.filter { now.timeIntervalSince($0) <= 10.0 }
        for _ in 0..<presses {
            wpmKeyTimes.append(now)
        }
        if wpmKeyTimes.count >= 5, let first = wpmKeyTimes.first {
            let span = max(2.0, now.timeIntervalSince(first))
            let wpm = min(300, Int(round((Double(wpmKeyTimes.count) / 5.0) * (60.0 / span))))
            if wpm > todayPeakWPM { todayPeakWPM = wpm }
        }
        let prevCombo = currentCombo
        if now.timeIntervalSince(lastKeyPressTime) <= 2.5 {
            currentCombo += presses
        } else {
            currentCombo = presses
        }
        lastKeyPressTime = now
        if currentCombo > todayMaxCombo { todayMaxCombo = currentCombo }

        // Always count keys, even when typing animations are suppressed.
        guard activityLevel != .still, !isDockedAtEdge else { return }
        if isEscapingText {
            if state == .walk {
                let rage = !activityLevel.isCalm && currentCombo >= activeRageThreshold
                typingEndTime = now.addingTimeInterval(rage ? 1.25 : 0.95)
            }
            return
        }
        if activityLevel == .quiet, state == .typing, now.timeIntervalSince(lastTypingFrameTime) < 0.30 {
            typingEndTime = now.addingTimeInterval(0.95)
            return
        }
        lastTypingFrameTime = now

        skitQueue.removeAll()
        wanderTarget = nil
        typingHand = 1 - typingHand
        if !typeFrames.isEmpty {
            typeFrameIndex = (typeFrameIndex + 1) % typeFrames.count
        }
        if !rageTypeFrames.isEmpty {
            rageFrameIndex = (rageFrameIndex + 1) % rageTypeFrames.count
        }
        setState(.typing, springPop: false)
        actionEndTime = nil
        typingEndTime = now.addingTimeInterval(0.95)
        guard !activityLevel.isCalm else { return }

        let isRage = currentCombo >= activeRageThreshold
        let isWarmup = !isRage && currentCombo >= max(15, activeRageThreshold / 2)
        let crossedRageThreshold = (prevCombo < activeRageThreshold && currentCombo >= activeRageThreshold)
        if crossedRageThreshold {
            showBubble(activeRageQuote, duration: 2.5)
        }

        let strumImpulse: CGFloat = isRage ? 0.062 : (isWarmup ? 0.046 : 0.036)
        triggerSpringImpulse(sx: strumImpulse, sy: -strumImpulse)
        if isRage { typingEndTime = now.addingTimeInterval(1.25) }
        spawnTypingParticleIfNeeded(isRage: isRage, isWarmup: isWarmup)

        // Track typing burst (30+ keystrokes within 8 seconds) for Easter-egg trigger
        if activeTypingBurstActionId != nil {
            recentKeyTimes = recentKeyTimes.filter { now.timeIntervalSince($0) < 8.0 }
            for _ in 0..<presses {
                recentKeyTimes.append(now)
            }
            if recentKeyTimes.count >= 30 {
                pendingTypingBurst = true
                recentKeyTimes.removeAll()
            }
        }
        if wasSleeping && !activeWakeQuote.isEmpty {
            showBubble(activeWakeQuote, duration: 1.8)
        }
    }

    private func spawnTypingParticleIfNeeded(isRage: Bool, isWarmup: Bool) {
        guard petView != nil else { return }
        let pool = isRage ? activeRageParticles : activeTypingParticles
        guard !pool.isEmpty else { return }
        typingParticleCounter += 1
        let stride = isRage ? 2 : (isWarmup ? 2 : 3)
        guard typingParticleCounter % stride == 0 else { return }
        let sym = pool.randomElement() ?? "♪"
        let colors: [NSColor] = isRage
            ? [
                NSColor(calibratedRed: 1.0, green: 0.44, blue: 0.14, alpha: 1.0),
                NSColor(calibratedRed: 1.0, green: 0.78, blue: 0.16, alpha: 1.0),
                NSColor(calibratedRed: 1.0, green: 0.28, blue: 0.36, alpha: 1.0)
            ]
            : [
                NSColor(calibratedRed: 1.0, green: 0.42, blue: 0.62, alpha: 1.0),
                NSColor(calibratedRed: 0.98, green: 0.68, blue: 0.18, alpha: 1.0),
                NSColor(calibratedRed: 0.34, green: 0.74, blue: 0.98, alpha: 1.0)
            ]
        let p = FloatingParticle(
            symbol: sym,
            normX: CGFloat.random(in: 0.62...0.92),
            normY: CGFloat.random(in: 0.56...0.80),
            vx: CGFloat.random(in: -6.0...12.0),
            vy: CGFloat.random(in: isRage ? 30.0...44.0 : 22.0...32.0),
            swayPhase: Double.random(in: 0...(Double.pi * 2)),
            age: 0,
            maxAge: isRage ? 0.95 : 1.15,
            color: colors.randomElement() ?? .systemPink,
            fontSize: isRage ? CGFloat.random(in: 12.5...15.0) : CGFloat.random(in: 11.5...13.8)
        )
        petView.particles.append(p)
        if petView.particles.count > 10 {
            petView.particles.removeFirst(petView.particles.count - 10)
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
                (execDir.deletingLastPathComponent) + "/assets"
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
        let typePref = activeSkin?.config?.typePrefix ?? "type"
        typeFrames = loadSeq(typePref, count: 4)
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
        activeLowBatteryActionId = {
            let raw = cfg?.lowBatteryActionId?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (raw?.isEmpty == false) ? raw : "tired"
        }()
        activeHighCpuActionId = {
            let raw = cfg?.highCpuActionId?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (raw?.isEmpty == false) ? raw : "heat"
        }()
        activePetQuotes = cfg?.petQuotes ?? []
        activeStartleQuotes = cfg?.startleQuotes ?? []
        activePeekQuotes = cfg?.peekQuotes ?? []
        activeSkits = cfg?.skits ?? []
        activeFloatIdle = cfg?.floatIdle ?? false
        activeRageThreshold = max(10, cfg?.rageComboThreshold ?? 100)
        activeRageQuote = cfg?.rageComboQuote ?? "🔥 \(activeRageThreshold) 连击！键盘冒火啦！"
        activeTypingParticles = cfg?.typingParticles ?? []
        activeRageParticles = cfg?.rageTypingParticles ?? []
        typeFrameIndex = 0
        rageFrameIndex = 0
        typingParticleCounter = 0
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
        isDockedAtEdge = false
        autoNapWakeTime = nil
        pendingTypingBurst = false
        scheduleNextIdleSwitch()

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
            petView.rageComboThreshold = activeRageThreshold
            petView.particles.removeAll()
            petView.topBendX = 0
            petView.topStretchY = 0
            petView.currentImage = idleEyesImg ?? idleFrames.first
            lastPetRenderFingerprint = nil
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

    private func preferredInitialScreen() -> NSScreen? {
        let mainScreen = NSScreen.main ?? NSScreen.screens.first
        if hideInFullscreen, let main = mainScreen, isFullscreenAppActive(on: main) {
            if let nonFullscreen = NSScreen.screens.first(where: { !isFullscreenAppActive(on: $0) }) {
                return nonFullscreen
            }
        }
        return mainScreen
    }

    private func setupWindow() {
        let initialScreen = preferredInitialScreen()
        let screenFrame = initialScreen.map { safeVisibleFrame(for: $0) } ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let winW = max(petSize, 204)
        let winRect = NSRect(
            x: screenFrame.midX - winW / 2,
            y: screenFrame.minY + 10,
            width: winW,
            height: petSize + 44
        )
        window = PetWindow(
            contentRect: winRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.isFloatingPanel = true
        window.level = .statusBar // Must be set AFTER isFloatingPanel (which resets level to .floating!)
        window.hidesOnDeactivate = false
        window.canHide = false
        window.ignoresMouseEvents = false

        petView = PetView(frame: NSRect(origin: .zero, size: winRect.size))
        petView.wantsLayer = true
        petView.layer?.backgroundColor = NSColor.clear.cgColor
        petView.currentImage = idleFrames.first
        window.contentView = petView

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
        mirrorWindow.isFloatingPanel = true
        mirrorWindow.level = .statusBar // Must be set AFTER isFloatingPanel
        mirrorWindow.ignoresMouseEvents = true
        mirrorWindow.hidesOnDeactivate = false
        mirrorWindow.canHide = false
        mirrorPetView = PetView(frame: NSRect(origin: .zero, size: NSSize(width: 10, height: 10)))
        mirrorPetView.wantsLayer = true
        mirrorPetView.layer?.backgroundColor = NSColor.clear.cgColor
        mirrorWindow.contentView = mirrorPetView
        mirrorWindow.orderOut(nil)
        applyScreenSharePrivacy()
        applyFullscreenBehavior()
        if hideInFullscreen, let startScreen = initialScreen, isFullscreenAppActive(on: startScreen) {
            isHiddenForFullscreen = true
            window.orderOut(nil)
        } else {
            window.orderFrontRegardless()
        }

        let wsNC = NSWorkspace.shared.notificationCenter
        wsNC.addObserver(self, selector: #selector(onWorkspaceSpaceOrAppChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        wsNC.addObserver(self, selector: #selector(onWorkspaceSpaceOrAppChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        wsNC.addObserver(self, selector: #selector(onSystemDidWake), name: NSWorkspace.didWakeNotification, object: nil)
        wsNC.addObserver(self, selector: #selector(onSystemDidWake), name: NSWorkspace.screensDidWakeNotification, object: nil)
        wsNC.addObserver(self, selector: #selector(onSystemDidWake), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(onScreenParametersChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)

        NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp, .rightMouseDown]) { [weak self] event in
            guard let self = self, event.window == self.window else { return event }
            switch event.type {
            case .leftMouseDown:
                if self.isEscapingText { self.cancelTextAvoidance() }
                self.lastActivityTime = Date()
                self.lastHumanActivityTime = Date()
                self.autoNapWakeTime = nil
                self.skitQueue.removeAll()
                self.wanderTarget = nil
                self.peekEndTime = nil
                self.glideVelX = 0
                self.glideVelY = 0
                self.wasTossedByUser = false
                self.wasPeekingAtMouseDown = (self.state == .peek)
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
                        if self.state == .peek || self.isDockedAtEdge {
                            self.isDockedAtEdge = false
                            self.peekEndTime = nil
                            self.setState(.idle, springPop: false)
                        }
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
                    self.lastHumanActivityTime = Date()
                    if !self.movedDuringDrag {
                        self.handleLeftClick()
                    } else if self.tryDockAtScreenEdgeIfNear(releaseVelX: self.dragVelX) {
                        // Snapped cleanly into screen-edge head-peek!
                    } else {
                        self.wasTossedByUser = true
                        self.glideVelX = max(-18, min(18, self.dragVelX * 0.55))
                        self.glideVelY = max(-18, min(18, self.dragVelY * 0.55))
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
            menu.addItem(menuItem("召唤桌宠到当前屏幕", symbol: "location.circle", action: #selector(summonToMouseScreen)))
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
        reminderMenu.identifier = NSUserInterfaceItemIdentifier("reminderMenu")
        reminderMenu.delegate = self
        populateReminderMenu(reminderMenu)
        let reminderItem = menuItem("计时提醒", symbol: "timer")
        reminderItem.submenu = reminderMenu
        menu.addItem(reminderItem)

        let prefsMenu = NSMenu()
        let paused = activityLevel == .still
        let walkItem = menuItem(paused ? "自动溜达（静默暂停）" : "自动溜达", symbol: "figure.walk", action: paused ? nil : #selector(toggleAutoWalk))
        walkItem.state = autoWalk && !paused ? .on : .off
        prefsMenu.addItem(walkItem)

        let levelMenu = NSMenu()
        for level in ActivityLevel.allCases {
            let item = NSMenuItem(title: level.menuTitle, action: #selector(selectActivityLevel(_:)), keyEquivalent: "")
            item.representedObject = level.rawValue
            item.state = (level == activityLevel) ? .on : .off
            levelMenu.addItem(item)
        }
        let levelItem = menuItem("性格活跃度（\(activityLevel.title)）", symbol: "sparkles")
        levelItem.submenu = levelMenu
        prefsMenu.addItem(levelItem)

        let needsCapture = avoidText && !CGPreflightScreenCaptureAccess()
        let avoidItem = menuItem(needsCapture ? "智能避让文字（需录屏权限）" : "智能避让文字", symbol: "eye", action: #selector(toggleAvoidText))
        avoidItem.state = avoidText ? .on : .off
        prefsMenu.addItem(avoidItem)

        let followItem = menuItem(paused ? "自动跨屏跟随（静默暂停）" : "自动跨屏跟随", symbol: "display", action: paused ? nil : #selector(toggleFollowMouseScreen))
        followItem.state = followMouseScreen && !paused ? .on : .off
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

        let sysMenu = NSMenu()
        sysMenu.identifier = NSUserInterfaceItemIdentifier("systemStatusMenu")
        sysMenu.delegate = self
        populateSystemStatusMenu(sysMenu)
        let sysItem = menuItem(systemStatusMenuTitle(), symbol: "cpu")
        sysItem.identifier = NSUserInterfaceItemIdentifier("systemStatusRootItem")
        sysItem.submenu = sysMenu
        menu.addItem(sysItem)

        let aiMenu = NSMenu()
        aiMenu.identifier = NSUserInterfaceItemIdentifier("aiMonitorMenu")
        aiMenu.delegate = self
        populateAIMonitorMenu(aiMenu)
        let runCount = aiMonitor.snapshot.totalRunningCount
        let aiTitle = runCount > 0 ? "AI 助手（\(runCount) 个运行中）" : "AI 助手监控"
        let aiItem = menuItem(aiTitle, symbol: "bolt.horizontal.circle")
        aiItem.identifier = NSUserInterfaceItemIdentifier("aiMonitorRootItem")
        aiItem.submenu = aiMenu
        menu.addItem(aiItem)

        menu.identifier = NSUserInterfaceItemIdentifier("rootMenu")
        menu.delegate = self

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
        let id = menu.identifier?.rawValue ?? ""
        if id == "aiMonitorMenu" {
            populateAIMonitorMenu(menu)
        } else if id == "systemStatusMenu" {
            populateSystemStatusMenu(menu)
        } else if id == "rootMenu" {
            if let aiItem = menu.items.first(where: { $0.identifier?.rawValue == "aiMonitorRootItem" }) {
                let runCount = aiMonitor.snapshot.totalRunningCount
                aiItem.title = runCount > 0 ? "AI 助手（\(runCount) 个运行中）" : "AI 助手监控"
            }
            if let sysItem = menu.items.first(where: { $0.identifier?.rawValue == "systemStatusRootItem" }) {
                sysItem.title = systemStatusMenuTitle()
            }
        } else {
            populateReminderMenu(menu)
        }
    }

    private func setupAIMonitor() {
        aiMonitor.onSnapshotChanged = { [weak self] snapshot in
            guard let self = self else { return }
            self.aiMonitorPanelController?.update(snapshot: snapshot)
        }
        aiMonitor.onSessionsCompleted = { [weak self] sessions in
            guard let self = self, self.aiMonitor.alertsEnabled else { return }
            if self.state == .sleep {
                self.setState(.idle)
                self.scheduleNextIdleSwitch()
            }
            self.showBubble(AIAgentMonitor.completionMessage(sessions), duration: 5.5)
        }
        aiMonitor.onLowQuotaWarning = { [weak self] provider, bucket in
            guard let self = self, self.aiMonitor.alertsEnabled else { return }
            let pct = Int(bucket.remainingPercent.rounded())
            self.showBubble("⚠️ \(provider.displayName) \(bucket.shortLabel)只剩 \(pct)%", duration: 6.0)
        }
        aiMonitor.start()
    }

    private func setupSystemStatusMonitor() {
        systemStatusMonitor.onUpdate = { [weak self] sample, lowBatt, highCPU in
            self?.handleSystemStatus(sample: sample, lowBatteryActive: lowBatt, highCpuActive: highCPU)
        }
        systemStatusMonitor.start()
    }

    /// React to battery / CPU hysteresis flags. Never blocks the main thread beyond a cheap state check.
    private func handleSystemStatus(sample: SystemStatusSample, lowBatteryActive: Bool, highCpuActive: Bool) {
        latestSystemStatus = sample
        let wasLowBatt = systemLowBatteryActive
        let wasHighCPU = systemHighCpuActive
        systemLowBatteryActive = lowBatteryActive
        systemHighCpuActive = highCpuActive

        // Recovered: clear sticky status actions and let the idle scheduler resume.
        if wasLowBatt && !lowBatteryActive && !highCpuActive {
            clearSystemStatusPresentationIfNeeded()
        }
        if wasHighCPU && !highCpuActive && !lowBatteryActive {
            clearSystemStatusPresentationIfNeeded()
        }

        guard lowBatteryActive || highCpuActive else { return }
        guard canPresentSystemStatusReaction() else { return }

        let now = Date()
        guard now.timeIntervalSince(lastSystemStatusActionTime) >= systemStatusActionCooldown else { return }

        // Battery takes priority when both are active (charge reminder is more urgent).
        if lowBatteryActive {
            presentSystemStatusReaction(
                actionId: activeLowBatteryActionId,
                bubble: batteryReminderQuote(percent: sample.batteryPercent),
                bubbleKey: &lastBatteryBubbleTime,
                now: now
            )
            return
        }
        if highCpuActive {
            presentSystemStatusReaction(
                actionId: activeHighCpuActionId,
                bubble: "电脑要起飞啦",
                bubbleKey: &lastCpuBubbleTime,
                now: now
            )
        }
    }

    private func canPresentSystemStatusReaction() -> Bool {
        if isDragging || isHiddenForFullscreen || presentedReminder != nil { return false }
        if typingEndTime != nil || state == .typing { return false }
        if !skitQueue.isEmpty { return false }
        if walkTarget != nil { return false }
        // Don't interrupt a user-triggered / random special already playing.
        if actionEndTime != nil {
            switch state {
            case .basketball, .dance, .extraAction, .sleep, .peek:
                return false
            default:
                break
            }
        }
        switch state {
        case .idle, .walk, .sleep, .peek:
            return true
        default:
            return false
        }
    }

    private func presentSystemStatusReaction(actionId: String?, bubble: String, bubbleKey: inout Date, now: Date) {
        lastSystemStatusActionTime = now
        if now.timeIntervalSince(bubbleKey) >= systemStatusBubbleCooldown && !bubble.isEmpty {
            bubbleKey = now
            showBubble(bubble, duration: 3.2)
        }
        guard !activityLevel.isCalm, !isDockedAtEdge else { return }
        skitQueue.removeAll()
        wanderTarget = nil
        peekEndTime = nil
        isDockedAtEdge = false
        autoNapWakeTime = nil

        let played = triggerActionById(actionId, showQuote: false)
        if !played {
            // Custom skins without tired/heat frames: idle + bubble only (never crash).
            if state == .sleep || state == .peek || state == .walk {
                setState(.idle)
            }
            scheduleNextIdleSwitch()
        }
    }

    private func clearSystemStatusPresentationIfNeeded() {
        // Only auto-clear when we are currently playing a system-status extra action.
        guard actionEndTime != nil else { return }
        if case .extraAction(let idx) = state, idx >= 0, idx < extraActions.count {
            let id = extraActions[idx].id
            if id == activeLowBatteryActionId || id == activeHighCpuActionId {
                actionEndTime = nil
                setState(.idle)
                scheduleNextIdleSwitch()
            }
        }
    }

    private func batteryReminderQuote(percent: Double?) -> String {
        let pctText: String
        if let p = percent {
            pctText = "\(Int(p.rounded()))%"
        } else {
            pctText = "偏低"
        }
        // Prefer a quote from the skin's tired action when available.
        if let id = activeLowBatteryActionId,
           let extra = extraActions.first(where: { $0.id == id }),
           let q = extra.quotes.randomElement(), !q.isEmpty {
            return q
        }
        return "电量 \(pctText)，快充电啦 🔋"
    }

    private func systemStatusMenuTitle() -> String {
        if systemLowBatteryActive && systemHighCpuActive {
            return "系统状态（低电量 / 高负载）"
        }
        if systemLowBatteryActive {
            return "系统状态（低电量 ⚠️）"
        }
        if systemHighCpuActive {
            return "系统状态（高负载 🔥）"
        }
        return "系统状态"
    }

    private func thermalStateText(_ state: ProcessInfo.ThermalState) -> String {
        switch state {
        case .nominal: return "正常"
        case .fair: return "轻度升温"
        case .serious: return "发热严重 🔥"
        case .critical: return "过热警告 🔥"
        @unknown default: return "未知"
        }
    }

    private func populateSystemStatusMenu(_ menu: NSMenu) {
        menu.removeAllItems()
        if let sample = latestSystemStatus {
            let cpuInt = Int(sample.cpuPercent.rounded())
            let cpuNote: String
            if systemHighCpuActive {
                cpuNote = "高负载触发中 🔥"
            } else if sample.cpuPercent >= SystemStatusMonitor.cpuEnterThreshold || sample.thermalSerious {
                cpuNote = "偏高（持续检测中）"
            } else {
                cpuNote = "正常"
            }
            let cpuItem = menuItem("CPU 占用：\(cpuInt)%（\(cpuNote)）", symbol: "cpu", action: #selector(refreshSystemStatusNow))
            cpuItem.target = self
            menu.addItem(cpuItem)

            let thermalItem = menuItem("热压力：\(thermalStateText(sample.thermalState))", symbol: "thermometer.medium", action: #selector(refreshSystemStatusNow))
            thermalItem.target = self
            menu.addItem(thermalItem)

            if sample.hasBattery, let pct = sample.batteryPercent {
                let pctInt = Int(pct.rounded())
                let battNote = systemLowBatteryActive ? "低电量触发中 ⚠️" : (sample.isPluggedIn ? "已插电" : "使用电池")
                let battSymbol = sample.isPluggedIn ? "battery.100.bolt" : (systemLowBatteryActive ? "battery.25" : "battery.75")
                let battItem = menuItem("电池电量：\(pctInt)%（\(battNote)）", symbol: battSymbol, action: #selector(refreshSystemStatusNow))
                battItem.target = self
                menu.addItem(battItem)
            } else {
                let battItem = menuItem("电池电量：无内置电池", symbol: "powerplug", action: #selector(refreshSystemStatusNow))
                battItem.target = self
                menu.addItem(battItem)
            }

            let linkageText: String
            if systemLowBatteryActive && systemHighCpuActive {
                linkageText = "低电量 + 高 CPU 联动中"
            } else if systemLowBatteryActive {
                linkageText = "低电量联动中"
            } else if systemHighCpuActive {
                linkageText = "高 CPU 联动中"
            } else {
                linkageText = "正常待命"
            }
            let linkageItem = menuItem("桌宠联动：\(linkageText)", symbol: "pawprint", action: #selector(refreshSystemStatusNow))
            linkageItem.target = self
            menu.addItem(linkageItem)
        } else {
            let loadingItem = menuItem("正在采集 CPU 与电量数据…", symbol: "hourglass")
            loadingItem.isEnabled = false
            menu.addItem(loadingItem)
        }

        menu.addItem(.separator())
        let refreshItem = menuItem("立即刷新采样", symbol: "arrow.clockwise", action: #selector(refreshSystemStatusNow))
        refreshItem.target = self
        menu.addItem(refreshItem)
    }

    @objc private func refreshSystemStatusNow() {
        systemStatusMonitor.refreshNow()
        if let sample = latestSystemStatus {
            let cpuInt = Int(sample.cpuPercent.rounded())
            if sample.hasBattery, let pct = sample.batteryPercent {
                showBubble("CPU \(cpuInt)% · 电量 \(Int(pct.rounded()))%", duration: 2.2)
            } else {
                showBubble("当前 CPU 占用 \(cpuInt)%", duration: 2.2)
            }
        } else {
            showBubble("正在刷新系统状态…", duration: 1.8)
        }
    }

    private func populateAIMonitorMenu(_ menu: NSMenu) {
        menu.removeAllItems()
        let snap = aiMonitor.snapshot

        let openItem = menuItem("打开 AI 额度与会话面板…", symbol: "macwindow", action: #selector(showAIMonitorPanel))
        openItem.target = self
        menu.addItem(openItem)
        menu.addItem(.separator())

        if !snap.hasAnyInstalled {
            let empty = menuItem("未检测到 Codex / Antigravity / Trae（点击查看配置）", symbol: "info.circle", action: #selector(showAIMonitorPanel))
            empty.target = self
            menu.addItem(empty)
        } else {
            if snap.codex.isInstalled {
                let cCount = snap.codex.runningSessions.count
                let stateTxt = cCount > 0 ? "运行中 (\(cCount))" : "空闲"
                let quotaTxt = snap.codex.compactQuotaSummary
                let line = quotaTxt.isEmpty ? "Codex · \(stateTxt)" : "Codex · \(stateTxt) · \(quotaTxt)"
                let item = menuItem(line, symbol: cCount > 0 ? "circle.fill" : "circle", action: #selector(showAIMonitorPanel))
                item.target = self
                menu.addItem(item)

                let tok = snap.codex.dailyTokens
                if tok.hasUsage {
                    let tokLine = "  今日 Token：\(AIAgentMonitor.formatTokenCount(tok.totalTokens))（入 \(AIAgentMonitor.formatTokenCount(tok.inputTokens)) · 缓 \(AIAgentMonitor.formatTokenCount(tok.cacheReadTokens)) · 出 \(AIAgentMonitor.formatTokenCount(tok.outputTokens))）"
                    let tokItem = menuItem(tokLine, symbol: "chart.bar.xaxis")
                    tokItem.isEnabled = false
                    menu.addItem(tokItem)
                }
            }
            if snap.antigravity.isInstalled {
                let aCount = snap.antigravity.runningSessions.count
                let stateTxt = aCount > 0 ? "运行中 (\(aCount))" : "空闲"
                let quotaTxt = snap.antigravity.compactQuotaSummary
                let line = quotaTxt.isEmpty ? "Antigravity · \(stateTxt)" : "Antigravity · \(stateTxt) · \(quotaTxt)"
                let item = menuItem(line, symbol: aCount > 0 ? "circle.fill" : "circle", action: #selector(showAIMonitorPanel))
                item.target = self
                menu.addItem(item)

                let tok = snap.antigravity.dailyTokens
                if tok.hasUsage {
                    let tokLine = "  今日 Token：\(AIAgentMonitor.formatTokenCount(tok.totalTokens))（入 \(AIAgentMonitor.formatTokenCount(tok.inputTokens)) · 缓 \(AIAgentMonitor.formatTokenCount(tok.cacheReadTokens)) · 出 \(AIAgentMonitor.formatTokenCount(tok.outputTokens))）"
                    let tokItem = menuItem(tokLine, symbol: "chart.bar.xaxis")
                    tokItem.isEnabled = false
                    menu.addItem(tokItem)
                }
            }
            if snap.trae.isInstalled {
                let tCount = snap.trae.runningSessions.count
                let stateTxt = tCount > 0 ? "运行中 (\(tCount))" : "空闲"
                let item = menuItem("Trae · \(stateTxt)", symbol: tCount > 0 ? "circle.fill" : "circle", action: #selector(showAIMonitorPanel))
                item.target = self
                menu.addItem(item)
            }
        }

        menu.addItem(.separator())
        let refreshItem = menuItem(snap.antigravity.isRefreshingQuota ? "正在刷新额度与会话…" : "立即刷新额度与会话", symbol: "arrow.clockwise", action: #selector(refreshAIMonitorNow))
        refreshItem.target = self
        refreshItem.isEnabled = !snap.antigravity.isRefreshingQuota
        menu.addItem(refreshItem)

        let alertsItem = menuItem("完工与低额度桌宠提醒", symbol: "bell", action: #selector(toggleAIMonitorAlerts))
        alertsItem.target = self
        alertsItem.state = aiMonitor.alertsEnabled ? .on : .off
        menu.addItem(alertsItem)

        if snap.antigravity.isInstalled {
            let hookInstalled = (snap.antigravity.hookStatus == .installed)
            let hookTitle = hookInstalled ? "Antigravity 实时 Hook：已接入（点此卸载）" : "一键接入 Antigravity 实时会话 Hook"
            let hookItem = menuItem(hookTitle, symbol: hookInstalled ? "checkmark.circle" : "link.badge.plus", action: #selector(toggleAntigravityHookFromMenu))
            hookItem.target = self
            menu.addItem(hookItem)
        }

        if snap.trae.isInstalled {
            let hookInstalled = (snap.trae.hookStatus == .installed)
            let hookTitle = hookInstalled ? "Trae 实时 Hook：已接入（点此卸载）" : "一键接入 Trae 实时会话 Hook"
            let hookItem = menuItem(hookTitle, symbol: hookInstalled ? "checkmark.circle" : "link.badge.plus", action: #selector(toggleTraeHookFromMenu))
            hookItem.target = self
            menu.addItem(hookItem)
        }
    }

    @objc func showAIMonitorPanel() {
        if aiMonitorPanelController == nil {
            aiMonitorPanelController = AIMonitorPanelController(
                monitor: aiMonitor,
                hideInScreenShare: { [weak self] in self?.hideInScreenShare ?? true },
                onToast: { [weak self] msg in
                    self?.showBubble(msg, duration: 2.8)
                }
            )
        }
        aiMonitorPanelController?.showPanel()
        aiMonitor.refreshNow(includeQuota: true)
    }

    @objc func refreshAIMonitorNow() {
        aiMonitor.refreshNow(includeQuota: true)
        showBubble("正在刷新 AI 状态与额度…", duration: 1.8)
    }

    @objc func toggleAIMonitorAlerts() {
        aiMonitor.alertsEnabled.toggle()
        showBubble(aiMonitor.alertsEnabled ? "已开启 AI 完工与低额度提醒 🔔" : "已关闭 AI 桌宠提醒", duration: 2.2)
        aiMonitorPanelController?.update(snapshot: aiMonitor.snapshot)
    }

    @objc func toggleAntigravityHookFromMenu() {
        if aiMonitor.snapshot.antigravity.hookStatus == .installed {
            let res = aiMonitor.uninstallAntigravityHook()
            showBubble(res.ok ? "已卸载 Antigravity 实时 Hook" : "卸载失败：\(res.message)", duration: 2.6)
        } else {
            let res = aiMonitor.installAntigravityHook()
            showBubble(res.ok ? "Antigravity 实时会话已接入 ✅" : "接入失败：\(res.message)", duration: 3.0)
        }
        aiMonitor.refreshNow(includeQuota: false)
    }

    @objc func toggleTraeHookFromMenu() {
        if aiMonitor.snapshot.trae.hookStatus == .installed {
            let res = aiMonitor.uninstallTraeHook()
            showBubble(res.ok ? "已卸载 Trae 实时 Hook" : "卸载失败：\(res.message)", duration: 2.6)
        } else {
            let res = aiMonitor.installTraeHook()
            showBubble(res.ok ? "Trae 实时会话已接入 ✅" : "接入失败：\(res.message)", duration: 3.0)
        }
        aiMonitor.refreshNow(includeQuota: false)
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

        // Calendar (EventKit) meeting countdown section
        menu.addItem(.separator())
        let calToggle = menuItem("开会前 \(calendarLeadMinutes) 分钟提醒", symbol: "calendar.badge.clock", action: #selector(toggleCalendarReminder))
        calToggle.target = self
        calToggle.state = calendarReminderEnabled ? .on : .off
        menu.addItem(calToggle)

        if calendarReminderEnabled {
            if calendarMonitor.isAuthorized {
                let nowDate = Date()
                if let next = calendarMonitor.upcomingMeetings.first(where: { $0.startDate > nowDate }) {
                    let tf = DateFormatter()
                    tf.dateFormat = "HH:mm"
                    let timeStr = tf.string(from: next.startDate)
                    let mins = max(1, Int(ceil(next.startDate.timeIntervalSince(nowDate) / 60.0)))
                    let remainStr = mins >= 60 ? "\(mins / 60) 小时 \(mins % 60) 分" : "\(mins) 分钟"
                    let shortTitle = next.title.count > 14 ? String(next.title.prefix(13)) + "…" : next.title
                    let nextItem = menuItem("下场：\(timeStr) \(shortTitle)（\(remainStr)后）", symbol: "clock", action: #selector(refreshCalendarNow))
                    nextItem.target = self
                    menu.addItem(nextItem)
                } else {
                    let noneItem = menuItem("未来 24 小时暂无待开会议（点此刷新）", symbol: "calendar", action: #selector(refreshCalendarNow))
                    noneItem.target = self
                    menu.addItem(noneItem)
                }
            } else {
                let authTitle = calendarMonitor.isDeniedOrRestricted
                    ? "未获日历权限（点此去系统设置开启）"
                    : "点击授权访问 macOS 日历"
                let authItem = menuItem(authTitle, symbol: "exclamationmark.triangle", action: #selector(authorizeCalendarAccess))
                authItem.target = self
                menu.addItem(authItem)
            }

            let leadMenu = NSMenu()
            for m in [1, 3, 5, 10] {
                let item = menuItem("提前 \(m) 分钟", symbol: "bell", action: #selector(selectCalendarLeadMinutes(_:)))
                item.target = self
                item.tag = m
                item.state = (m == calendarLeadMinutes) ? .on : .off
                leadMenu.addItem(item)
            }
            let leadRoot = menuItem("会议提前时间（\(calendarLeadMinutes) 分钟）", symbol: "bell.badge")
            leadRoot.submenu = leadMenu
            menu.addItem(leadRoot)
        }
    }

    private func setupCalendarMonitor() {
        calendarMonitor.onMeetingDue = { [weak self] meeting, minsLeft in
            self?.handleUpcomingMeetingDue(meeting: meeting, minutesLeft: minsLeft)
        }
        calendarMonitor.start(enabled: calendarReminderEnabled, leadMinutes: calendarLeadMinutes)
    }

    @objc private func toggleCalendarReminder() {
        calendarReminderEnabled.toggle()
        UserDefaults.standard.set(calendarReminderEnabled, forKey: "calendarReminderEnabled")
        if calendarReminderEnabled {
            if calendarMonitor.isAuthorized {
                calendarMonitor.start(enabled: true, leadMinutes: calendarLeadMinutes)
                showBubble("已开启开会前 \(calendarLeadMinutes) 分钟提醒 📅", duration: 2.2)
            } else {
                authorizeCalendarAccess()
            }
        } else {
            calendarMonitor.stop()
            dismissMeetingBanner()
            showBubble("已关闭会议日程提醒", duration: 2.0)
        }
    }

    @objc private func authorizeCalendarAccess() {
        if calendarMonitor.isDeniedOrRestricted {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
                NSWorkspace.shared.open(url)
            }
            showBubble("请在系统设置中允许 PawDesk 访问日历 📅", duration: 3.0)
            return
        }
        calendarMonitor.requestAccess { [weak self] granted in
            guard let self = self else { return }
            if granted {
                self.calendarMonitor.start(enabled: self.calendarReminderEnabled, leadMinutes: self.calendarLeadMinutes)
                self.showBubble("日历已连接，开会前 \(self.calendarLeadMinutes) 分钟提醒你 📅", duration: 2.8)
            } else {
                self.showBubble("未获得日历权限，无法提醒会议", duration: 2.6)
            }
        }
    }

    @objc private func refreshCalendarNow() {
        calendarMonitor.refreshNow()
        if let next = calendarMonitor.upcomingMeetings.first {
            let mins = max(1, Int(ceil(next.startDate.timeIntervalSinceNow / 60.0)))
            showBubble("下场会议还有 \(mins) 分钟 📅", duration: 2.2)
        } else {
            showBubble("未来 24 小时暂无待开会议 ✨", duration: 2.0)
        }
    }

    @objc private func selectCalendarLeadMinutes(_ sender: NSMenuItem) {
        calendarLeadMinutes = sender.tag
        calendarMonitor.start(enabled: calendarReminderEnabled, leadMinutes: calendarLeadMinutes)
        showBubble("已改为开会前 \(calendarLeadMinutes) 分钟提醒 📅", duration: 2.0)
    }

    private func handleUpcomingMeetingDue(meeting: UpcomingMeeting, minutesLeft: Int) {
        // 1. Run pet over near the user's current cursor so it visibly rushes over to remind you!
        let mouse = NSEvent.mouseLocation
        let targetScreen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? window.screen ?? NSScreen.main
        if let screen = targetScreen, !activityLevel.isCalm, !isDockedAtEdge {
            let vf = safeVisibleFrame(for: screen)
            let winW = window.frame.width
            let winH = window.frame.height
            let rawX = mouse.x + (mouse.x > vf.midX ? -winW - 24 : 32)
            let rawY = mouse.y - winH * 0.45
            let tx = max(vf.minX + 10, min(vf.maxX - winW - 10, rawX))
            let ty = max(vf.minY + 10, min(vf.maxY - winH - 10, rawY))
            if isHiddenForFullscreen {
                isHiddenForFullscreen = false
                lastFullscreenCheckTime = Date().addingTimeInterval(10.0)
                window.orderFrontRegardless()
            }
            startWalking(to: NSPoint(x: tx, y: ty), on: screen)
        }
        let shortTitle = meeting.title.count > 10 ? String(meeting.title.prefix(9)) + "…" : meeting.title
        showBubble("📅 还有 \(minutesLeft) 分钟开会！\(shortTitle)", duration: 8.0)

        // 2. Show a sleek non-activating frosted-glass Meeting HUD card at top-center of active screen
        showMeetingBanner(meeting: meeting, minutesLeft: minutesLeft)
    }

    private func showMeetingBanner(meeting: UpcomingMeeting, minutesLeft: Int) {
        dismissMeetingBanner()
        meetingBannerURL = meeting.url

        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? window.screen ?? NSScreen.main
        let vf = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        let hasLink = meeting.url != nil
        let bannerW: CGFloat = hasLink ? 410 : 356
        let bannerH: CGFloat = 78
        let rect = NSRect(
            x: vf.midX - bannerW / 2,
            y: vf.maxY - bannerH - 18,
            width: bannerW,
            height: bannerH
        )

        let panel = NSPanel(
            contentRect: rect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isFloatingPanel = true
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.sharingType = hideInScreenShare ? .none : .readOnly
        panel.alphaValue = 0

        let container = NSVisualEffectView(frame: NSRect(origin: .zero, size: rect.size))
        container.material = .popover
        container.blendingMode = .behindWindow
        container.state = .active
        container.wantsLayer = true
        container.layer?.cornerRadius = 16
        container.layer?.masksToBounds = true
        container.layer?.borderWidth = 1.2
        container.layer?.borderColor = NSColor.systemBlue.withAlphaComponent(0.45).cgColor

        let avatarView = NSImageView(frame: NSRect(x: 12, y: 15, width: 48, height: 48))
        avatarView.imageScaling = .scaleProportionallyUpOrDown
        avatarView.image = idleFrames.first
        container.addSubview(avatarView)

        let textW = bannerW - (hasLink ? 210 : 146)
        let titleLabel = NSTextField(labelWithString: "📅 还有 \(minutesLeft) 分钟开会！")
        titleLabel.font = NSFont.systemFont(ofSize: 14, weight: .bold)
        titleLabel.textColor = .labelColor
        titleLabel.frame = NSRect(x: 68, y: 44, width: textW, height: 20)
        container.addSubview(titleLabel)

        let tf = DateFormatter()
        tf.dateFormat = "HH:mm"
        var detail = "\(tf.string(from: meeting.startDate)) · \(meeting.title)"
        if let loc = meeting.location, !loc.isEmpty {
            detail += "（\(loc)）"
        }
        let subLabel = NSTextField(labelWithString: detail)
        subLabel.font = NSFont.systemFont(ofSize: 12, weight: .regular)
        subLabel.textColor = .secondaryLabelColor
        subLabel.lineBreakMode = .byTruncatingTail
        subLabel.frame = NSRect(x: 68, y: 18, width: textW, height: 18)
        container.addSubview(subLabel)

        if hasLink {
            let joinBtn = NSButton(title: "打开会议", target: self, action: #selector(openMeetingLinkFromBanner))
            joinBtn.bezelStyle = .rounded
            joinBtn.font = NSFont.systemFont(ofSize: 12, weight: .semibold)
            joinBtn.frame = NSRect(x: bannerW - 150, y: 24, width: 72, height: 30)
            container.addSubview(joinBtn)
        }

        let okBtn = NSButton(title: "知道了", target: self, action: #selector(dismissMeetingBanner))
        okBtn.bezelStyle = .rounded
        okBtn.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        okBtn.frame = NSRect(x: bannerW - 74, y: 24, width: 62, height: 30)
        container.addSubview(okBtn)

        panel.contentView = container
        panel.orderFrontRegardless()
        meetingBannerPanel = panel

        NSSound(named: NSSound.Name("Glass"))?.play()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.22
            panel.animator().alphaValue = 1.0
        }

        let work = DispatchWorkItem { [weak self] in
            self?.dismissMeetingBanner()
        }
        meetingBannerDismissWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 20.0, execute: work)
    }

    @objc private func openMeetingLinkFromBanner() {
        if let url = meetingBannerURL {
            NSWorkspace.shared.open(url)
        }
        dismissMeetingBanner()
    }

    @objc private func dismissMeetingBanner() {
        meetingBannerDismissWork?.cancel()
        meetingBannerDismissWork = nil
        meetingBannerURL = nil
        if let panel = meetingBannerPanel {
            meetingBannerPanel = nil
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.18
                panel.animator().alphaValue = 0
            }, completionHandler: {
                panel.orderOut(nil)
            })
        }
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
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue + 1)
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
        guard lvl != activityLevel else { return }
        activityLevel = lvl
        UserDefaults.standard.set(raw, forKey: "activityLevel")
        petView.alphaValue = 1
        lastTextCheckTime = .distantPast
        mouseOtherScreenSince = nil
        lastCareTriggerTime = Date()
        if lvl.isCalm {
            skitQueue.removeAll()
            recentKeyTimes.removeAll()
            pendingTypingBurst = false
            typingEndTime = nil
            actionEndTime = nil
            autoNapWakeTime = nil
            petView.particles.removeAll()
            petView.rageComboCount = 0
            springScaleX = 1
            springScaleY = 1
            springVelX = 0
            springVelY = 0
            smoothBob = 0
            smoothShakeX = 0
            glideVelX = 0
            glideVelY = 0
            wasTossedByUser = false
            wanderTarget = nil
            if !isDockedAtEdge {
                smoothTilt = 0
                smoothPeekShift = 0
                peekEndTime = nil
                setState(.idle, springPop: false)
            }
        }
        statusItem.menu = buildMenu(includeEasterEggs: true)
        scheduleNextIdleSwitch()
        showBubble("已切换为\(lvl.title)", duration: 1.6)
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

    private func hasAdjacentScreen(onRight: Bool, from screen: NSScreen) -> Bool {
        let sf = screen.frame
        let probe = NSPoint(x: onRight ? sf.maxX + 20 : sf.minX - 20, y: window.frame.midY)
        return NSScreen.screens.contains { $0 != screen && $0.frame.contains(probe) }
    }

    private func enterDockedEdgePeek(onRight: Bool, on screen: NSScreen, docked: Bool = true, showQuote: Bool = true) {
        let v = safeVisibleFrame(for: screen)
        let targetX = onRight ? (v.maxX - window.frame.width) : v.minX
        let targetY = max(v.minY + 12, min(v.maxY - window.frame.height - 12, window.frame.origin.y))
        window.setFrameOrigin(NSPoint(x: targetX, y: targetY))
        peekOnRightEdge = onRight
        isDockedAtEdge = docked
        peekEndTime = docked ? nil : Date().addingTimeInterval(Double.random(in: 10.0...16.0))
        wanderTarget = nil
        textWalkPosition = nil
        walkTarget = nil
        glideVelX = 0
        glideVelY = 0
        wasTossedByUser = false
        skitQueue.removeAll()
        actionEndTime = nil
        typingEndTime = nil
        pendingTypingBurst = false
        autoNapWakeTime = nil
        setState(.peek, springPop: false)
        if !activityLevel.isCalm { triggerSpringImpulse(sx: -0.09, sy: 0.10) }
        if showQuote && !activityLevel.isCalm {
            if let pq = activePeekQuotes.randomElement(), !pq.isEmpty {
                showBubble(pq, duration: 2.6)
            } else {
                showBubble("探个头看看你在忙啥～", duration: 2.4)
            }
        }
        syncCrossScreenMirror()
    }

    private func tryDockAtScreenEdgeIfNear(releaseVelX: CGFloat) -> Bool {
        let mouseLoc = NSEvent.mouseLocation
        guard let screen = (NSScreen.screens.first(where: { $0.frame.contains(mouseLoc) }) ?? window.screen ?? NSScreen.main) else {
            return false
        }
        let v = safeVisibleFrame(for: screen)
        let wf = window.frame
        let petMidX = wf.midX
        let distLeft = petMidX - v.minX
        let distRight = v.maxX - petMidX
        let mouseDistLeft = mouseLoc.x - v.minX
        let mouseDistRight = v.maxX - mouseLoc.x
        let spriteLeftEdge = petMidX - petSize * 0.42
        let spriteRightEdge = petMidX + petSize * 0.42

        // Require pushing the pet's body right against the screen edge (or tossing firmly into it) to avoid accidental docking
        let nearLeft = !hasAdjacentScreen(onRight: false, from: screen)
            && (spriteLeftEdge <= v.minX + 12 || mouseDistLeft <= 18 || (releaseVelX < -6.0 && spriteLeftEdge <= v.minX + 42))
        let nearRight = !hasAdjacentScreen(onRight: true, from: screen)
            && (spriteRightEdge >= v.maxX - 12 || mouseDistRight <= 18 || (releaseVelX > 6.0 && spriteRightEdge >= v.maxX - 42))

        if nearLeft && (!nearRight || distLeft <= distRight) {
            enterDockedEdgePeek(onRight: false, on: screen, docked: true, showQuote: true)
            return true
        }
        if nearRight {
            enterDockedEdgePeek(onRight: true, on: screen, docked: true, showQuote: true)
            return true
        }
        return false
    }

    private func startEdgePeek() {
        guard let screen = (window.screen ?? NSScreen.main) else { return }
        let v = safeVisibleFrame(for: screen)
        let cur = window.frame.origin
        let canRight = !hasAdjacentScreen(onRight: true, from: screen)
        let canLeft = !hasAdjacentScreen(onRight: false, from: screen)
        guard canRight || canLeft else { startSmoothWander(); return }
        let goRight = canRight && (!canLeft || (cur.x + window.frame.width / 2) >= v.midX)
        peekOnRightEdge = goRight
        isDockedAtEdge = false
        let edgeX = goRight ? (v.maxX - window.frame.width) : v.minX
        let edgeY = max(v.minY + 30, min(v.maxY - window.frame.height - 60, cur.y + CGFloat.random(in: -55...75)))
        wanderTarget = NSPoint(x: edgeX, y: edgeY)
        wanderStartDist = max(1, hypot(edgeX - cur.x, edgeY - cur.y))
        setState(.walk)
        peekEndTime = Date().addingTimeInterval(Double.random(in: 10.0...16.0))
        nextIdleWalkSwitch = Date().addingTimeInterval(18.0)
    }

    private func startSmoothWander() {
        guard activityLevel != .still, !walkFrames.isEmpty, let screen = (window.screen ?? NSScreen.main) else { return }
        let v = safeVisibleFrame(for: screen)
        let cur = window.frame.origin
        let distance = activityLevel.wanderDistance
        var dx = CGFloat.random(in: distance.horizontal) * (Bool.random() ? 1.0 : -1.0)
        var targetX = cur.x + dx
        if targetX < v.minX + 16 || targetX > v.maxX - window.frame.width - 16 {
            dx = -dx
            targetX = max(v.minX + 16, min(v.maxX - window.frame.width - 16, cur.x + dx))
        }
        // Allow lively 2D desktop strolling (utilizing side, back, and front walk cycles!)
        let maxY = activeFloatIdle && !activityLevel.isCalm
            ? (v.minY + min(340, v.height * 0.55))
            : (v.maxY - window.frame.height - 48)
        let dy = CGFloat.random(in: -distance.vertical...distance.vertical)
        let targetY = max(v.minY + 14, min(max(v.minY + 14, maxY), cur.y + dy))
        direction = targetX >= cur.x ? 1.0 : -1.0
        wanderTarget = NSPoint(x: targetX, y: targetY)
        wanderStartDist = max(1.0, hypot(targetX - cur.x, targetY - cur.y))
        peekEndTime = nil
        isDockedAtEdge = false
        setState(.walk)
        nextIdleWalkSwitch = Date().addingTimeInterval(12.0)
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
        guard !activityLevel.isCalm else { return }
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
            lastTextCheckTime = .distantPast
        } else {
            cancelTextAvoidance()
            petView.alphaValue = 1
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
        UserDefaults.standard.set(followMouseScreen, forKey: "followMouseScreen")
        mouseOtherScreenSince = nil
        statusItem.menu = buildMenu(includeEasterEggs: true)
        showBubble(followMouseScreen ? "已开启自动跨屏跟随 🖥️" : "已关闭自动跨屏跟随", duration: 2.0)
    }

    private func applyScreenSharePrivacy() {
        let sharing: NSWindow.SharingType = hideInScreenShare ? .none : .readOnly
        window?.sharingType = sharing
        mirrorWindow?.sharingType = sharing
        reminderBannerPanel?.sharingType = sharing
        meetingBannerPanel?.sharingType = sharing
        aiMonitorPanelController?.applyScreenSharePrivacy(hideInScreenShare)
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
            ? [.canJoinAllSpaces, .ignoresCycle]
            : [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window?.collectionBehavior = behavior
        mirrorWindow?.collectionBehavior = behavior
    }

    @objc func toggleHideInFullscreen() {
        hideInFullscreen.toggle()
        UserDefaults.standard.set(hideInFullscreen, forKey: "hideInFullscreenEnabled")
        applyFullscreenBehavior()
        if !hideInFullscreen, window != nil {
            // Re-order so WindowServer immediately re-registers .fullScreenAuxiliary for fullscreen Spaces
            window.orderOut(nil)
            mirrorWindow?.orderOut(nil)
        }
        updateFullscreenVisibility(force: true)
        statusItem.menu = buildMenu(includeEasterEggs: true)
        showBubble(hideInFullscreen ? "全屏时我会自动躲起来 🫥" : "已关闭全屏自动隐藏", duration: 2.2)
    }

    @objc private func onWorkspaceSpaceOrAppChanged() {
        for delay in [0.12, 0.55, 1.15] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self = self else { return }
                self.updateFullscreenVisibility(force: true)
                self.ensureWindowVisibleAndOnScreen(forceOrderFront: !self.hideInFullscreen)
            }
        }
    }

    @objc private func onSystemDidWake() {
        for delay in [0.6, 1.8] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self = self else { return }
                self.lastObservedKeyDownCounter = CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown)
                self.hasInitializedKeyDownCounter = true
                self.lastStatsSampleTime = Date()
                self.clampWindowIntoVisibleScreenIfNeeded(forceRecover: true)
                self.updateFullscreenVisibility(force: true)
                self.ensureWindowVisibleAndOnScreen(forceOrderFront: !self.hideInFullscreen)
                if delay < 1.0 {
                    self.systemStatusMonitor.refreshNow()
                    self.calendarMonitor.refreshNow()
                }
            }
        }
    }

    @objc private func onScreenParametersChanged() {
        for delay in [0.3, 1.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self = self else { return }
                self.clampWindowIntoVisibleScreenIfNeeded(forceRecover: true)
                self.updateFullscreenVisibility(force: true)
                self.ensureWindowVisibleAndOnScreen(forceOrderFront: !self.hideInFullscreen)
            }
        }
    }

    /// Returns the screen's visibleFrame while also reserving the global bottom Dock height
    /// across all monitors so the pet never parks in a bottom Dock zone before the Dock jumps over.
    private func safeVisibleFrame(for screen: NSScreen) -> NSRect {
        let vf = screen.visibleFrame
        let globalBottomDock = NSScreen.screens
            .map { max(0, $0.visibleFrame.minY - $0.frame.minY) }
            .max() ?? 0
        let minY = max(vf.minY, screen.frame.minY + globalBottomDock)
        let delta = max(0, minY - vf.minY)
        return NSRect(x: vf.minX, y: minY, width: vf.width, height: max(120, vf.height - delta))
    }

    /// Approximate screen-space rectangle of the visible pet sprite (excluding transparent window padding).
    private func visiblePetBodyRect(for wf: NSRect) -> NSRect {
        let bodyW = petSize * 0.72
        let bodyH = petSize * 0.80
        let shiftX: CGFloat = (state == .peek) ? smoothPeekShift : 0
        return NSRect(
            x: wf.midX + shiftX - bodyW / 2.0,
            y: wf.minY + 6.0,
            width: bodyW,
            height: bodyH
        )
    }

    private func totalVisibleRatioOnScreens(for rect: NSRect) -> CGFloat {
        let area = rect.width * rect.height
        guard area > 1.0 else { return 0 }
        var visibleArea: CGFloat = 0
        for s in NSScreen.screens {
            let inter = s.frame.intersection(rect)
            if !inter.isNull && inter.width > 0 && inter.height > 0 {
                visibleArea += inter.width * inter.height
            }
        }
        return min(1.0, visibleArea / area)
    }

    private func clampOrigin(_ origin: NSPoint, winSize: NSSize, inside v: NSRect) -> NSPoint {
        let minX = v.minX + 6
        let maxX = max(minX, v.maxX - winSize.width - 6)
        let minY = v.minY + 6
        let maxY = max(minY, v.maxY - winSize.height - 6)
        let cx = origin.x.isFinite ? max(minX, min(maxX, origin.x)) : v.midX - winSize.width / 2
        let cy = origin.y.isFinite ? max(minY, min(maxY, origin.y)) : v.minY + 12
        return NSPoint(x: cx, y: cy)
    }

    private func clampWindowIntoVisibleScreenIfNeeded(forceRecover: Bool = false) {
        guard let window = self.window, !isDragging else { return }
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return }

        let wf = window.frame
        let coordsValid = wf.origin.x.isFinite && wf.origin.y.isFinite && wf.width.isFinite && wf.height.isFinite
        let bodyRect = coordsValid ? visiblePetBodyRect(for: wf) : .zero
        let visibleRatio = coordsValid ? totalVisibleRatioOnScreens(for: bodyRect) : 0

        // If docked/peeking at an edge that now has an adjacent screen (e.g. external monitor plugged in), release peek
        if state == .peek || isDockedAtEdge {
            if let scr = currentPetScreen(), !coordsValid || visibleRatio < 0.28 || (forceRecover && hasAdjacentScreen(onRight: peekOnRightEdge, from: scr)) {
                isDockedAtEdge = false
                peekEndTime = nil
                smoothPeekShift = 0
                if state == .peek { setState(.idle, springPop: false) }
            }
        }

        let minAllowedRatio: CGFloat = (state == .peek) ? 0.28 : 0.55
        if coordsValid && visibleRatio >= minAllowedRatio {
            // Even when visible, ensure pet is not buried under the bottom Dock or top menu bar
            if let screen = currentPetScreen() {
                let v = safeVisibleFrame(for: screen)
                let spriteTop = wf.minY + 6 + petSize * 0.85
                if wf.origin.y < v.minY + 4 || spriteTop > v.maxY + 8 {
                    let clampedY = max(v.minY + 10, min(v.maxY - wf.height - 6, wf.origin.y))
                    let clampedX = (state == .peek)
                        ? (peekOnRightEdge ? (v.maxX - wf.width) : v.minX)
                        : max(v.minX + 10, min(v.maxX - wf.width - 10, wf.origin.x))
                    window.setFrameOrigin(NSPoint(x: clampedX, y: clampedY))
                    syncCrossScreenMirror()
                }
            }
            return
        }

        // Pet is substantially off-screen or in an invalid coordinate void — recover cleanly onto an active screen
        let target = currentPetScreen() ?? NSScreen.main ?? screens.first!
        let v = safeVisibleFrame(for: target)
        let recovered = coordsValid
            ? clampOrigin(wf.origin, winSize: wf.size, inside: v)
            : NSPoint(x: v.midX - wf.width / 2, y: v.minY + 14)

        isDockedAtEdge = false
        peekEndTime = nil
        smoothPeekShift = 0
        glideVelX = 0
        glideVelY = 0
        wasTossedByUser = false
        if state == .peek { setState(.idle, springPop: false) }

        // Clear any walk/escape targets that point outside all available displays
        if let tgt = walkTarget, !screens.contains(where: { $0.frame.contains(NSPoint(x: tgt.x + wf.width / 2, y: tgt.y + wf.height / 2)) }) {
            textWalkPosition = nil
            walkTarget = nil
            walkWaypoints.removeAll()
            if state == .walk { setState(.idle, springPop: false) }
        }
        if let tgt = wanderTarget, !screens.contains(where: { $0.frame.contains(NSPoint(x: tgt.x + wf.width / 2, y: tgt.y + wf.height / 2)) }) {
            wanderTarget = nil
            if state == .walk { setState(.idle, springPop: false) }
        }

        window.setFrameOrigin(recovered)
        lastPetRenderFingerprint = nil
        petView.needsDisplay = true
        syncCrossScreenMirror()
        logDebug("watchdog: recovered off-screen pet to (\(Int(recovered.x)), \(Int(recovered.y))) (ratio=\(String(format: "%.2f", visibleRatio)))")
    }

    private func ensureWindowVisibleAndOnScreen(forceOrderFront: Bool = false) {
        guard let window = self.window, !isDragging, !isHiddenForFullscreen else { return }

        if NSApp.isHidden {
            NSApp.unhideWithoutActivation()
        }
        let expectedBehavior: NSWindow.CollectionBehavior = hideInFullscreen
            ? [.canJoinAllSpaces, .ignoresCycle]
            : [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        if window.collectionBehavior != expectedBehavior {
            window.collectionBehavior = expectedBehavior
            mirrorWindow?.collectionBehavior = expectedBehavior
        }
        if window.canHide {
            window.canHide = false
            mirrorWindow?.canHide = false
        }

        let needsVisibilityRepair = forceOrderFront
            || !window.isVisible
            || !window.isOnActiveSpace
            || window.alphaValue < 0.99
            || window.level != .statusBar

        if needsVisibilityRepair {
            if window.alphaValue < 0.99 { window.alphaValue = 1.0 }
            if window.level != .statusBar { window.level = .statusBar }
            if petView.currentImage == nil {
                petView.currentImage = idleEyesImg ?? idleFrames.first
            }
            window.orderFrontRegardless()
            if !window.isOnActiveSpace {
                window.orderOut(nil)
                window.orderFrontRegardless()
            }
            lastPetRenderFingerprint = nil
            petView.needsDisplay = true
            if !forceOrderFront {
                logDebug("watchdog: restored window visibility (visible=\(window.isVisible), onActiveSpace=\(window.isOnActiveSpace))")
            }
        }

        clampWindowIntoVisibleScreenIfNeeded(forceRecover: false)
    }

    private struct FullscreenCheckSnapshot {
        let cgScreen: CGRect
        let screenCount: Int
        let isMainScreen: Bool
        let frontmostPID: pid_t?
        let myPID: pid_t
        let axTrusted: Bool
    }

    private func isFullscreenAppActive(on screen: NSScreen) -> Bool {
        let screens = NSScreen.screens
        let primaryH = screens.first?.frame.height ?? screen.frame.height
        let cgScreen = CGRect(
            x: screen.frame.minX,
            y: primaryH - screen.frame.maxY,
            width: screen.frame.width,
            height: screen.frame.height
        )
        let snap = FullscreenCheckSnapshot(
            cgScreen: cgScreen,
            screenCount: screens.count,
            isMainScreen: (screen == NSScreen.main),
            frontmostPID: NSWorkspace.shared.frontmostApplication?.processIdentifier,
            myPID: ProcessInfo.processInfo.processIdentifier,
            axTrusted: AXIsProcessTrusted()
        )
        return Self.isFullscreenAppActive(snapshot: snap)
    }

    private static func isFullscreenAppActive(snapshot: FullscreenCheckSnapshot) -> Bool {
        let cgScreen = snapshot.cgScreen
        let myPID = snapshot.myPID

        // Signal 1: Accessibility AXFullScreen on frontmost app (exact truth when granted)
        if snapshot.axTrusted,
           let frontPID = snapshot.frontmostPID,
           frontPID != myPID {
            let appEl = AXUIElementCreateApplication(frontPID)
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
                    } else if snapshot.screenCount == 1 || snapshot.isMainScreen {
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
        var pidBundleCache: [pid_t: String] = [:]

        for w in winList {
            let pid = w[kCGWindowOwnerPID as String] as? pid_t ?? 0
            if pid == myPID { continue }
            let alpha = w[kCGWindowAlpha as String] as? Double ?? 0
            guard alpha >= 0.5 else { continue }
            let layer = w[kCGWindowLayer as String] as? Int ?? -1
            guard layer == 0 || (layer >= 26 && alpha >= 0.95) else { continue }
            let owner = w[kCGWindowOwnerName as String] as? String ?? ""
            if owner == "Window Server" || owner == "MenuBarAgent" { continue }
            guard let bDict = w[kCGWindowBounds as String] as? NSDictionary,
                  let b = CGRect(dictionaryRepresentation: bDict) else { continue }

            // Geometry fast-reject BEFORE expensive NSRunningApplication lookup
            let coversFullFrame = b.width >= cgScreen.width - 4 && b.height >= cgScreen.height - 4
                && abs(b.minX - cgScreen.minX) <= 4 && abs(b.minY - cgScreen.minY) <= 4
            let coversNotchSpace = !hasVisibleMenuBar
                && (snapshot.frontmostPID == nil || pid == snapshot.frontmostPID)
                && b.width >= cgScreen.width - 4
                && b.height >= cgScreen.height - 44
                && abs(b.minX - cgScreen.minX) <= 4
                && b.minY <= cgScreen.minY + 44
                && b.maxY >= cgScreen.maxY - 4
            guard coversFullFrame || coversNotchSpace else { continue }

            let bid: String
            if let cached = pidBundleCache[pid] {
                bid = cached
            } else {
                let resolved = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? ""
                pidBundleCache[pid] = resolved
                bid = resolved
            }
            if ignoredBundles.contains(bid) { continue }
            return true
        }
        return false
    }

    private func currentPetScreen() -> NSScreen? {
        if let s = window?.screen {
            return s
        }
        if let wf = window?.frame {
            let center = NSPoint(x: wf.midX, y: wf.midY)
            if let byCenter = NSScreen.screens.first(where: { $0.frame.contains(center) }) {
                return byCenter
            }
            var bestScreen: NSScreen? = nil
            var bestArea: CGFloat = 0
            for s in NSScreen.screens {
                let inter = s.frame.intersection(wf)
                if !inter.isNull {
                    let area = inter.width * inter.height
                    if area > bestArea {
                        bestArea = area
                        bestScreen = s
                    }
                }
            }
            if let bestScreen {
                return bestScreen
            }
        }
        return NSScreen.main ?? NSScreen.screens.first
    }

    private func updateFullscreenVisibility(force: Bool) {
        guard window != nil, !isDragging else { return }
        if !hideInFullscreen {
            if isHiddenForFullscreen {
                isHiddenForFullscreen = false
                mouseOtherScreenSince = nil
                window.orderFrontRegardless()
                syncCrossScreenMirror()
            } else if force {
                window.orderFrontRegardless()
                syncCrossScreenMirror()
            }
            return
        }
        let now = Date()
        if !force && now.timeIntervalSince(lastFullscreenCheckTime) < 1.0 { return }
        if isCheckingFullscreen { return }
        lastFullscreenCheckTime = now

        guard let screen = currentPetScreen() else { return }
        let screens = NSScreen.screens
        let primaryH = screens.first?.frame.height ?? screen.frame.height
        let cgScreen = CGRect(
            x: screen.frame.minX,
            y: primaryH - screen.frame.maxY,
            width: screen.frame.width,
            height: screen.frame.height
        )
        let snap = FullscreenCheckSnapshot(
            cgScreen: cgScreen,
            screenCount: screens.count,
            isMainScreen: (screen == NSScreen.main),
            frontmostPID: NSWorkspace.shared.frontmostApplication?.processIdentifier,
            myPID: ProcessInfo.processInfo.processIdentifier,
            axTrusted: AXIsProcessTrusted()
        )
        isCheckingFullscreen = true

        fullscreenCheckQueue.async { [weak self] in
            let shouldHide = Self.isFullscreenAppActive(snapshot: snap)
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isCheckingFullscreen = false
                guard self.window != nil, !self.isDragging, self.hideInFullscreen else { return }
                if shouldHide && !self.isHiddenForFullscreen {
                    self.isHiddenForFullscreen = true
                    self.mouseOtherScreenSince = nil
                    self.window.orderOut(nil)
                    self.mirrorWindow?.orderOut(nil)
                } else if !shouldHide && self.isHiddenForFullscreen {
                    self.isHiddenForFullscreen = false
                    self.mouseOtherScreenSince = nil
                    self.window.orderFrontRegardless()
                    self.lastPetRenderFingerprint = nil
                    self.clampWindowIntoVisibleScreenIfNeeded(forceRecover: false)
                    self.syncCrossScreenMirror()
                }
            }
        }
    }

    private func checkCrossScreenRecoveryWhileHidden(now: Date) {
        guard window != nil, !isDragging, !isDockedAtEdge, activityLevel != .still,
              hideInFullscreen, followMouseScreen, NSScreen.screens.count > 1 else {
            mouseOtherScreenSince = nil
            return
        }
        let mouse = NSEvent.mouseLocation
        guard let mouseScreen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }),
              let petScreen = currentPetScreen(),
              mouseScreen != petScreen else {
            mouseOtherScreenSince = nil
            return
        }
        if let since = mouseOtherScreenSince {
            if now.timeIntervalSince(since) > 1.5 {
                if isFullscreenAppActive(on: mouseScreen) {
                    mouseOtherScreenSince = now.addingTimeInterval(-0.5)
                    return
                }
                mouseOtherScreenSince = nil
                textWalkPosition = nil
                walkTarget = nil
                walkWaypoints.removeAll()
                wanderTarget = nil
                isDockedAtEdge = false
                peekEndTime = nil
                glideVelX = 0
                glideVelY = 0
                wasTossedByUser = false

                let vFrame = mouseScreen.visibleFrame
                let winW = window.frame.width
                let winH = window.frame.height
                let targetX = max(vFrame.minX + 10, min(vFrame.maxX - winW - 10, mouse.x - winW / 2))
                let targetY = max(vFrame.minY + 14, min(vFrame.maxY - winH - 10, vFrame.minY + 14))
                window.setFrameOrigin(NSPoint(x: targetX, y: targetY))
                isHiddenForFullscreen = false
                lastFullscreenCheckTime = now
                setState(.idle, springPop: true)
                petView.currentImage = idleFrames.first
                petView.trackEyes = false
                petView.faceLeft = false
                window.orderFrontRegardless()
                syncCrossScreenMirror()
                if !activityLevel.isCalm, let q = crossScreenQuotes.randomElement(), !q.isEmpty {
                    showBubble(q, duration: 2.0)
                }
            }
        } else {
            mouseOtherScreenSince = now
        }
    }

    private func startWalking(to target: NSPoint, on targetScreen: NSScreen?) {
        let curScreen = currentPetScreen()
        let winSize = window.frame.size
        let safeTarget: NSPoint
        if let tgt = targetScreen {
            safeTarget = clampOrigin(target, winSize: winSize, inside: safeVisibleFrame(for: tgt))
        } else if let cur = curScreen {
            safeTarget = clampOrigin(target, winSize: winSize, inside: safeVisibleFrame(for: cur))
        } else {
            safeTarget = target
        }

        var points: [NSPoint] = []
        if let cur = curScreen, let tgt = targetScreen, cur != tgt {
            let cf = cur.frame
            let tf = tgt.frame
            let winW = winSize.width
            let winH = winSize.height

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
            } else {
                // Non-adjacent / diagonally offset monitors: hop directly onto target screen's safe edge so pet never walks through dead void
                let tv = safeVisibleFrame(for: tgt)
                let entryX = (tf.midX >= cf.midX) ? (tv.minX + 10) : (tv.maxX - winW - 10)
                let entryY = max(tv.minY + 10, min(tv.maxY - winH - 10, safeTarget.y))
                window.setFrameOrigin(NSPoint(x: entryX, y: entryY))
                syncCrossScreenMirror()
            }
        }
        points.append(safeTarget)

        setState(.walk)
        walkWaypoints = Array(points.dropFirst())
        walkTarget = points.first
        textWalkPosition = nil
        wanderTarget = nil
        peekEndTime = nil
        isDockedAtEdge = false
        skitQueue.removeAll()
        actionEndTime = nil
        nextIdleWalkSwitch = Date().addingTimeInterval(25.0)
    }

    @objc func summonToMouseScreen() {
        let mouse = NSEvent.mouseLocation
        guard let targetScreen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main ?? NSScreen.screens.first else { return }
        let vFrame = safeVisibleFrame(for: targetScreen)
        let winSize = window.frame.size
        let desired = NSPoint(
            x: mouse.x - winSize.width / 2,
            y: min(mouse.y - winSize.height * 0.4, vFrame.maxY - winSize.height - 16)
        )
        let target = clampOrigin(desired, winSize: winSize, inside: vFrame)

        isHiddenForFullscreen = false
        lastFullscreenCheckTime = Date().addingTimeInterval(6.0)
        isDockedAtEdge = false
        textWalkPosition = nil
        walkTarget = nil
        walkWaypoints.removeAll()
        wanderTarget = nil
        peekEndTime = nil
        skitQueue.removeAll()
        actionEndTime = nil
        autoNapWakeTime = nil
        glideVelX = 0
        glideVelY = 0
        wasTossedByUser = false
        smoothPeekShift = 0
        petView.horizontalShift = 0

        if NSApp.isHidden { NSApp.unhideWithoutActivation() }
        window.alphaValue = 1.0
        petView.alphaValue = 1
        lastTextCheckTime = .distantPast
        window.level = .statusBar
        window.setFrameOrigin(target)
        setState(.idle, springPop: true)
        petView.currentImage = idleEyesImg ?? idleFrames.first
        petView.faceLeft = false
        window.orderFrontRegardless()
        lastPetRenderFingerprint = nil
        petView.needsDisplay = true
        syncCrossScreenMirror()
        showBubble("我回来啦！🐾", duration: 2.2)
    }

    @objc func toggleAutoWalk() {
        autoWalk.toggle()
        UserDefaults.standard.set(autoWalk, forKey: "autoWalk")
        if !autoWalk && !isDockedAtEdge && walkTarget == nil {
            wanderTarget = nil
            peekEndTime = nil
            skitQueue.removeAll()
            if state == .walk || state == .peek || actionEndTime != nil {
                actionEndTime = nil
                setState(.idle, springPop: false)
            }
        }
        scheduleNextIdleSwitch()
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
        clampWindowIntoVisibleScreenIfNeeded(forceRecover: false)
    }

    @objc func resetPosition() {
        summonToMouseScreen()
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
        let ts = Int(Date().timeIntervalSince1970)
        guard let latestURL = URL(string: "https://github.com/\(githubRepo)/releases/latest?_ts=\(ts)") else {
            isCheckingUpdate = false
            return
        }
        let session = URLSession(configuration: .ephemeral)
        var req = URLRequest(url: latestURL, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 12)
        req.setValue("PawDesk/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")

        session.dataTask(with: req) { [weak self] pageData, response, error in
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
                    alert.buttons.last?.keyEquivalent = "\u{1b}"
                    alert.window.level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue + 1)
                    alert.window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
                    NSRunningApplication.current.activate(options: [.activateAllWindows])
                    NSApp.activate(ignoringOtherApps: true)
                    alert.window.makeKeyAndOrderFront(nil)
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
        lastHumanActivityTime = now
        autoNapWakeTime = nil
        skitQueue.removeAll()
        wanderTarget = nil
        peekEndTime = nil
        if wasPeekingAtMouseDown || state == .peek || isDockedAtEdge {
            wasPeekingAtMouseDown = false
            isDockedAtEdge = false
            if let screen = (window.screen ?? NSScreen.main) {
                let v = screen.visibleFrame
                var org = window.frame.origin
                let nudge = petSize * 0.52
                org.x = peekOnRightEdge
                    ? max(v.minX + 12, org.x - nudge)
                    : min(v.maxX - window.frame.width - 12, org.x + nudge)
                window.setFrameOrigin(org)
            }
            setState(.idle)
            triggerSpringImpulse(sx: -0.10, sy: 0.12)
            scheduleNextIdleSwitch()
            if let q = quotes.randomElement(), !q.isEmpty {
                showBubble(q, duration: 2.2)
            } else {
                showBubble("出来透气啦～", duration: 2.0)
            }
            syncCrossScreenMirror()
            return
        }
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

        guard activityLevel != .still, !isDragging, presentedReminder == nil, state != .typing, walkTarget == nil else {
            return
        }

        let petCenterX = window.frame.midX + smoothPeekShift
        let petCenterY = window.frame.minY + 6 + petSize * 0.48
        let dist = hypot(mouse.x - petCenterX, mouse.y - petCenterY)

        // 1. Edge-peek pop-out when the user brings the cursor near an AUTONOMOUS peeking pet
        // (NEVER pop out user-docked edge peeks on hover — those stay tucked until clicked or dragged out!)
        if state == .peek && !isDockedAtEdge && dist < 145 {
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
        if !activityLevel.isCalm,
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

    private func triggerRandomAction(showQuote: Bool = true) {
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
                triggerExtraAction(at: idx, showActionQuote: showQuote)
                return
            default:
                setState(picked)
                actionEndTime = Date().addingTimeInterval(3.5)
            }
        }
        if showQuote, let quote = quotes.randomElement(), !quote.isEmpty {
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
        let t = Timer.scheduledTimer(withTimeInterval: frameDT, repeats: true) { [weak self] _ in
            self?.updateFrame()
        }
        t.tolerance = 0.002
    }

    private func updateFrame() {
        tick += frameDT
        let now = Date()

        // Permissionless global keyDown polling (~30Hz) — runs even while hidden in fullscreen so daily stats stay accurate
        keyPollFrameCounter += 1
        if keyPollFrameCounter >= 2 {
            keyPollFrameCounter = 0
            pollKeyboardCounter(now: now)
        }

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
            checkCrossScreenRecoveryWhileHidden(now: now)
            return
        }
        if !isDragging && now.timeIntervalSince(lastVisibilityWatchdogTime) >= 1.5 {
            lastVisibilityWatchdogTime = now
            ensureWindowVisibleAndOnScreen(forceOrderFront: false)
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

        // Organic breathing + subtle grounded walk / typing groove scale
        let breathFreq = (state == .sleep) ? 1.55 : 2.35
        let breathAmp: CGFloat = (state == .idle || state == .sleep || state == .peek) ? 0.022 * activityLevel.idleMotion : 0.0
        let breath = CGFloat(sin(tick * breathFreq)) * breathAmp
        var liveScaleX: CGFloat = 1.0 - breath * 0.62
        var liveScaleY: CGFloat = 1.0 + breath
        if state == .walk && !activeFloatIdle {
            let strideWave = CGFloat(abs(sin(tick * 6.4 * .pi / 2.0))) - 0.5
            liveScaleX *= (1.0 - strideWave * 0.036)
            liveScaleY *= (1.0 + strideWave * 0.044)
        } else if state == .typing && !activityLevel.isCalm {
            let beatAmp: CGFloat = currentCombo >= activeRageThreshold ? 0.032 : (currentCombo >= max(15, activeRageThreshold / 2) ? 0.026 : 0.018)
            liveScaleX *= (typingHand == 0 ? (1.0 + beatAmp) : (1.0 - beatAmp * 0.65))
            liveScaleY *= (typingHand == 0 ? (1.0 - beatAmp * 0.85) : (1.0 + beatAmp * 0.85))
        }
        petView.scaleX = springScaleX * liveScaleX
        petView.scaleY = springScaleY * liveScaleY

        // Advance floating particles (musical notes / sparks)
        if !petView.particles.isEmpty {
            for i in petView.particles.indices {
                petView.particles[i].age += frameDT
            }
            petView.particles.removeAll { $0.age >= $0.maxAge }
        }

        // 3. Post-drag / startle release inertia glide with soft screen-edge bounce (or auto-tuck on user toss!)
        if !isDragging && (abs(glideVelX) > 0.15 || abs(glideVelY) > 0.15) {
            let curScreen = window.screen ?? NSScreen.main
            let v = curScreen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
            var origin = window.frame.origin
            origin.x += glideVelX
            origin.y += glideVelY
            var hitWall = false
            var hitLeftWall = false
            var hitRightWall = false
            if origin.x < v.minX {
                origin.x = v.minX
                glideVelX = -glideVelX * 0.45
                hitWall = true
                hitLeftWall = true
            } else if origin.x + window.frame.width > v.maxX {
                origin.x = v.maxX - window.frame.width
                glideVelX = -glideVelX * 0.45
                hitWall = true
                hitRightWall = true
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
            window.setFrameOrigin(origin)
            if wasTossedByUser, let scr = curScreen,
               (hitLeftWall && !hasAdjacentScreen(onRight: false, from: scr)) ||
               (hitRightWall && !hasAdjacentScreen(onRight: true, from: scr)) {
                enterDockedEdgePeek(onRight: hitRightWall, on: scr, docked: true, showQuote: true)
            } else {
                if hitWall {
                    triggerSpringImpulse(sx: 0.08, sy: -0.07)
                }
                glideVelX *= 0.87
                glideVelY *= 0.87
                if abs(glideVelX) <= 0.15 { glideVelX = 0 }
                if abs(glideVelY) <= 0.15 { glideVelY = 0 }
                if glideVelX == 0 && glideVelY == 0 {
                    wasTossedByUser = false
                }
            }
        }

        // 4. Typing, action, skit, and peek timers
        if let tEnd = typingEndTime, now > tEnd {
            typingEndTime = nil
            if isEscapingText { pendingTypingBurst = false }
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

        // 5. Optional skin-configured gradual auto-sleep after true user inactivity (checks mouse + keyboard!)
        if state == .sleep, let wakeAt = autoNapWakeTime, !isDragging {
            let userReturned = (tick - stateStartTick) > 4.0 && now.timeIntervalSince(lastHumanActivityTime) < 1.5
            let napFinished = autoWalk && now > wakeAt
            if userReturned || napFinished {
                autoNapWakeTime = nil
                lastActivityTime = now
                lastHumanActivityTime = now
                setState(.idle)
                scheduleNextIdleSwitch()
                if !activeWakeQuote.isEmpty {
                    showBubble(activeWakeQuote, duration: 2.0)
                }
            }
        } else if !activityLevel.isCalm, let sleepThreshold = activeAutoSleepSeconds,
                  !sleepFrames.isEmpty,
                  state == .idle,
                  !isDragging,
                  walkTarget == nil,
                  !isDockedAtEdge,
                  skitQueue.isEmpty,
                  now.timeIntervalSince(max(lastActivityTime, lastHumanActivityTime)) > sleepThreshold {
            autoNapWakeTime = now.addingTimeInterval(Double.random(in: 35.0...60.0))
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

        // 6. Schedule only spontaneous actions. Manual interactions and text avoidance stay available.
        if autoWalk && !isDragging && !isDockedAtEdge && walkTarget == nil &&
            actionEndTime == nil && typingEndTime == nil && skitQueue.isEmpty && now > nextIdleWalkSwitch {
            if state == .idle, let action = activityLevel.idleAction(roll: Double.random(in: 0..<1)) {
                scheduleNextIdleSwitch()
                switch action {
                case .wander:
                    startSmoothWander()
                case .peek:
                    startEdgePeek()
                case .skit:
                    if let skit = activeSkits.randomElement(), !skit.isEmpty {
                        startSkit(skit)
                    } else {
                        startSmoothWander()
                    }
                case .special:
                    let quoteChance = activityLevel == .lively ? 0.65 : 0.25
                    triggerRandomAction(showQuote: Double.random(in: 0..<1) < quoteChance)
                }
            } else if state == .walk {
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

        let hitRect: NSRect
        if state == .peek {
            let peekHitW = petSize * 0.74
            let peekHitX = peekOnRightEdge ? (window.frame.maxX - peekHitW) : window.frame.minX
            hitRect = NSRect(x: peekHitX, y: window.frame.minY + 8, width: peekHitW, height: petSize * 0.88)
        } else {
            let hitW = petSize * 0.66
            let hitH = petSize * 0.76
            hitRect = NSRect(
                x: window.frame.midX + smoothPeekShift - hitW / 2,
                y: window.frame.minY + 8,
                width: hitW,
                height: hitH
            )
        }
        let shouldIgnoreMouse = !isDragging && !hitRect.contains(mouse)
        if lastWindowIgnoresMouse != shouldIgnoreMouse {
            lastWindowIgnoresMouse = shouldIgnoreMouse
            window.ignoresMouseEvents = shouldIgnoreMouse
        }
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
            lastPetRenderFingerprint = nil
            petView.needsDisplay = true
            syncCrossScreenMirror()
            return
        }

        if state.checksTextUnderPet, avoidText, !isCheckingText,
           actionEndTime == nil, now.timeIntervalSince(lastTextCheckTime) > 3.5 {
            lastTextCheckTime = now
            checkUnderSelfAndEscapeAsync()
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
                petView.trackEyes = activityLevel != .still && idleEyesImg != nil
                petView.currentImage = petView.trackEyes ? idleEyesImg : idleFrames.first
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
                let idleBreathWave = CGFloat(sin(tick * 2.35))
                let idleSway = CGFloat(sin(tick * 1.15) * 1.45)
                targetBob = curiousBob * 0.45 + (idleBreathWave + 1.0) * 0.65
                targetTilt = curiousTilt * 0.85 + idleSway
            }

            targetBob *= activityLevel.idleMotion
            targetTilt *= activityLevel.idleMotion

            // Periodic care Easter egg (e.g. every 30 min of active use)
            if !activityLevel.isCalm, let careId = activeCareActionId,
               actionEndTime == nil && typingEndTime == nil && !isDragging,
               Date().timeIntervalSince(lastCareTriggerTime) >= activeCareIntervalSeconds {
                lastCareTriggerTime = Date()
                _ = triggerActionById(careId, showQuote: true)
            }

            if activityLevel != .still && followMouseScreen && NSScreen.screens.count > 1 && actionEndTime == nil && typingEndTime == nil {
                if let mouseScreen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }),
                   let petScreen = currentPetScreen(),
                   mouseScreen != petScreen {
                    if let since = mouseOtherScreenSince {
                        let delay = activityLevel == .quiet ? 15.0 : 4.0
                        if now.timeIntervalSince(since) > delay {
                            if hideInFullscreen && isFullscreenAppActive(on: mouseScreen) {
                                // Skip walking onto a fullscreen display when auto-hide is enabled; re-check in ~1s
                                mouseOtherScreenSince = now.addingTimeInterval(1 - delay)
                            } else {
                                mouseOtherScreenSince = nil
                                let vFrame = mouseScreen.visibleFrame
                                let targetX = max(vFrame.minX + 10, min(vFrame.maxX - window.frame.width - 10, mouse.x - window.frame.width / 2))
                                let targetY = vFrame.minY + 14
                                startWalking(to: NSPoint(x: targetX, y: targetY), on: mouseScreen)
                                if !activityLevel.isCalm, Double.random(in: 0..<1) < 0.35, let q = crossScreenQuotes.randomElement(), !q.isEmpty {
                                    showBubble(q, duration: 2.0)
                                }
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
            if let target = walkTarget, var position = textWalkPosition {
                let delta = target.y - position.y
                position.y += max(-walkStep, min(walkStep, delta))
                window.setFrameOrigin(position)
                textWalkPosition = position
                if abs(delta) <= walkStep {
                    walkTarget = nil
                    textWalkPosition = nil
                    lastTextCheckTime = now
                }
            }
            if evaluateNaturalBlink() {
                petView.currentImage = idleFrames[1]
                petView.trackEyes = false
            } else {
                petView.trackEyes = activityLevel != .still && idleEyesImg != nil
                petView.currentImage = petView.trackEyes ? idleEyesImg : idleFrames.first
            }
            petView.faceLeft = false
            // Tuck body gently behind screen edge while keeping enough of the head/body clearly visible
            let edgeOffset = (window.frame.width - petSize) / 2.0 + petSize * 0.28
            targetPeekShift = peekOnRightEdge ? edgeOffset : -edgeOffset
            let peekBreath = CGFloat(sin(tick * 2.1))
            targetTilt = (peekOnRightEdge ? 20.0 : -20.0) + peekBreath * 1.6 * activityLevel.idleMotion
            targetBob = (activeFloatIdle ? (peekBreath * 2.4) : ((peekBreath + 1.0) * 0.8)) * activityLevel.idleMotion
        case .walk:
            let walkFPS = activeFloatIdle ? 5.0 : 6.4
            let idx = frameIndex(count: walkFrames.count, fps: walkFPS, pingPong: false)
            petView.currentImage = walkFrames.isEmpty ? (idleEyesImg ?? idleFrames.first) : walkFrames[idx]
            targetBob = activeFloatIdle
                ? CGFloat(sin(tick * 4.2) * 3.0)
                : CGFloat(abs(sin(tick * walkFPS * .pi / 2.0)) * 2.9)

            // 1. Escaping text or cross-screen summoned path (60fps step)
            if let target = walkTarget {
                var origin = textWalkPosition ?? window.frame.origin
                let dx = target.x - origin.x
                let dy = target.y - origin.y
                let dist = hypot(dx, dy)
                if dist <= walkStep {
                    window.setFrameOrigin(target)
                    if !walkWaypoints.isEmpty {
                        walkTarget = walkWaypoints.removeFirst()
                    } else {
                        let resumeTyping = isEscapingText && typingEndTime != nil
                        if isEscapingText { lastTextCheckTime = now }
                        textWalkPosition = nil
                        walkTarget = nil
                        scheduleNextIdleSwitch()
                        if resumeTyping {
                            setState(.typing, springPop: false)
                        } else if !activityLevel.isCalm, Double.random(in: 0..<1) < 0.30, triggerActionById(activeEscapeDoneActionId, showQuote: true) {
                            // Trigger post-escape Easter egg
                        } else {
                            setState(.idle)
                            petView.currentImage = idleFrames.first
                            petView.faceLeft = false
                        }
                    }
                } else {
                    origin.x += (dx / dist) * walkStep
                    origin.y += (dy / dist) * walkStep
                    if isEscapingText { textWalkPosition = origin }
                    if abs(dy) > abs(dx) {
                        let frames = dy > 0 ? moveUpFrames : moveDownFrames
                        let fIdx = frameIndex(count: frames.count, fps: walkFPS, pingPong: false)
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
                    if avoidText && peekEndTime == nil && !isCheckingText && now.timeIntervalSince(lastTextCheckTime) > 0.9 {
                        lastTextCheckTime = now
                        checkTextAheadAsync()
                    }
                    let progress = max(0.0, min(1.0, 1.0 - Double(dist / max(1.0, wanderStartDist))))
                    let ease = sin(progress * .pi)
                    let speed = CGFloat(0.55 + 0.90 * ease) * (activityLevel == .quiet ? 0.6 : 1)
                    origin.x += (dx / dist) * speed
                    origin.y += (dy / dist) * speed
                    direction = dx >= 0 ? 1.0 : -1.0
                    if abs(dy) > abs(dx) * 1.15 && !(dy > 0 ? moveUpFrames : moveDownFrames).isEmpty {
                        let frames = dy > 0 ? moveUpFrames : moveDownFrames
                        let fIdx = frameIndex(count: frames.count, fps: walkFPS, pingPong: false)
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

            if avoidText && !isCheckingText && now.timeIntervalSince(lastTextCheckTime) > 0.9 {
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
            let isRage = !activityLevel.isCalm && currentCombo >= activeRageThreshold
            let isWarmup = !isRage && currentCombo >= max(15, activeRageThreshold / 2)
            if isRage {
                petView.rageComboCount = currentCombo
                targetShakeX = CGFloat(sin(tick * 42.0) * 2.2)
                if !rageTypeFrames.isEmpty {
                    let idx = rageFrameIndex % rageTypeFrames.count
                    petView.currentImage = rageTypeFrames[idx]
                    petView.trackEyes = false
                    petView.isTyping = false
                    targetBob = (typingHand == 0 ? 3.2 : 0.4)
                    targetTilt = CGFloat(sin(tick * 26.0) * 3.2)
                } else if !typeFrames.isEmpty {
                    let idx = typeFrameIndex % typeFrames.count
                    petView.currentImage = typeFrames[idx]
                    petView.trackEyes = false
                    petView.isTyping = false
                    targetBob = (typingHand == 0 ? 3.0 : 0.4)
                    targetTilt = CGFloat(sin(tick * 28.0) * 2.6)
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
                    let idx = typeFrameIndex % typeFrames.count
                    petView.currentImage = typeFrames[idx]
                    petView.trackEyes = false
                    petView.isTyping = false
                    if isWarmup {
                        targetBob = (typingHand == 0 ? 3.0 : 0.5)
                        targetTilt = CGFloat(sin(tick * 15.0) * 4.2)
                        targetShakeX = CGFloat(sin(tick * 26.0) * 0.65)
                    } else {
                        targetBob = (typingHand == 0 ? 2.1 : 0.3)
                        targetTilt = CGFloat(sin(tick * 9.5) * 2.6) + (typingHand == 0 ? -1.4 : 1.4)
                    }
                } else {
                    petView.currentImage = idleEyesImg ?? idleFrames.first
                    petView.trackEyes = (idleEyesImg != nil)
                    petView.isTyping = true
                    petView.typingHand = typingHand
                    targetBob = (typingHand == 0 ? 1.5 : 0.0)
                    targetTilt = (typingHand == 0 ? -1.5 : 1.5)
                }
            }
            if activityLevel.isCalm {
                targetBob = 0
                targetTilt = 0
                targetShakeX = 0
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
        smoothPeekShift += (targetPeekShift - smoothPeekShift) * 0.24
        petView.bobOffset = smoothBob
        petView.tiltAngle = smoothTilt
        petView.shakeOffsetX = smoothShakeX
        petView.horizontalShift = smoothPeekShift
        if petView.currentImage == nil {
            petView.currentImage = idleEyesImg ?? idleFrames.first
        }

        // Adaptive visual redraw cadence + dirty fingerprint check (60fps when active, 20-30fps when calm)
        visualFrameCounter += 1
        let isHighMotion = (state == .walk || state == .typing)
            || abs(glideVelX) > 0.05 || abs(glideVelY) > 0.05
            || abs(springScaleX - 1.0) > 0.004 || abs(springVelX) > 0.05
            || abs(springScaleY - 1.0) > 0.004 || abs(springVelY) > 0.05
            || abs(topBendX) > 0.25 || abs(topStretchY) > 0.25
            || !petView.particles.isEmpty
            || (bubbleEndTime != nil && petView.bubbleAlpha < 0.99)
        let isMidMotion = (state == .basketball || state == .dance || {
            if case .extraAction = state { return true }
            return false
        }()) || (petView.trackEyes && hypot(mouse.x - window.frame.midX, mouse.y - window.frame.midY) < 240)
        let frameStride = isHighMotion ? 1 : (isMidMotion ? 2 : 3)
        let forceParticleFrame = !petView.particles.isEmpty
        if forceParticleFrame || (visualFrameCounter % frameStride == 0) {
            let fp = petView.renderFingerprint()
            if forceParticleFrame || fp != lastPetRenderFingerprint {
                lastPetRenderFingerprint = fp
                petView.needsDisplay = true
                syncCrossScreenMirror()
            } else if state == .walk || abs(glideVelX) > 0.05 || abs(glideVelY) > 0.05 {
                syncCrossScreenMirror()
            }
        } else if state == .walk || abs(glideVelX) > 0.05 || abs(glideVelY) > 0.05 {
            syncCrossScreenMirror()
        }
    }

    private func syncCrossScreenMirror() {
        guard window != nil, mirrorWindow != nil else { return }
        if isHiddenForFullscreen {
            if mirrorWindow.isVisible {
                mirrorWindow.orderOut(nil)
            }
            return
        }
        let screens = NSScreen.screens
        if screens.count <= 1 {
            if mirrorWindow.isVisible {
                mirrorWindow.orderOut(nil)
            }
            return
        }
        let wf = window.frame
        let primaryScreen = window.screen
        guard let otherScreen = screens.first(where: { $0 != primaryScreen && $0.frame.intersects(wf) }) else {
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
        mirrorPetView.alphaValue = petView.alphaValue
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
        mirrorPetView.rageComboThreshold = petView.rageComboThreshold
        mirrorPetView.particles = petView.particles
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
            // Invert Vision's text quadrilateral before taking bounds. Rotating the
            // axis-aligned bounding box back would include empty space beside a line.
            let corners = [o.topLeft, o.topRight, o.bottomRight, o.bottomLeft]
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

    private func hasVisualDetail(in cgImg: CGImage) -> Bool {
        let w = 64, h = 64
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
            return true
        }
        ctx.interpolationQuality = .low
        ctx.draw(cgImg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var edgeCount = 0
        for y in 0..<(h - 1) {
            let row = y * w
            let nextRow = row + w
            for x in 0..<(w - 1) {
                let c = Int(gray[row + x])
                if abs(c - Int(gray[row + x + 1])) > 14 || abs(c - Int(gray[nextRow + x])) > 14 {
                    edgeCount += 1
                }
            }
        }
        return Double(edgeCount) / Double((w - 1) * (h - 1)) > 0.008
    }

    private func checkUnderSelfAndEscapeAsync() {
        guard #available(macOS 14.0, *) else { return }
        guard avoidText, !isDragging, !isHiddenForFullscreen, walkTarget == nil,
              state.checksTextUnderPet, actionEndTime == nil, presentedReminder == nil,
              !screenCaptureFailed, CGPreflightScreenCaptureAccess(), let screen = (window.screen ?? NSScreen.main), !isCheckingText else { return }
        let sFrame = screen.frame
        let vFrame = safeVisibleFrame(for: screen)
        let targetDisplayID = displayID(for: screen)
        let winFrame = window.frame
        let winNum = CGWindowID(window.windowNumber)
        let mirrorWinNum = mirrorWindow != nil ? CGWindowID(mirrorWindow.windowNumber) : 0
        let layout = PetTextLayout(window: winFrame, size: petSize, peekRight: state == .peek ? peekOnRightEdge : nil)
        let scanLevel = activityLevel
        isCheckingText = true

        Task(priority: .utility) {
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
            guard let display = content.displays.first(where: { $0.displayID == targetDisplayID }) else {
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

            var curOverlap = layout.overlap(textRects, at: winFrame.origin)
            // Fallback for diagonal/tilted text (e.g. 45°-65° chart labels): only run rotated OCR when local crop actually has detail
            if curOverlap <= 30 {
                let petCenter = CGPoint(x: layout.body.midX, y: layout.body.midY)
                let probeRect = CGRect(x: petCenter.x - 160, y: petCenter.y - 160, width: 320, height: 320)
                if let (probeCG, probeAppKit) = self.cropCGImage(cgImg, appKitRect: probeRect, in: sFrame),
                   self.hasVisualDetail(in: probeCG) {
                    let tiltedLocal = self.detectTextRectsRotated(cgImg: probeCG, screenFrame: probeAppKit, degrees: -45)
                        + self.detectTextRectsRotated(cgImg: probeCG, screenFrame: probeAppKit, degrees: 45)
                    if !tiltedLocal.isEmpty {
                        textRects.append(contentsOf: tiltedLocal)
                        curOverlap = layout.overlap(textRects, at: winFrame.origin)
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
            let blocked = curOverlap > 30
            let stayPut = scanLevel == .still && layout.peekRight == nil
            let target = blocked && !stayPut ? layout.nearestClearOrigin(in: vFrame, avoiding: textRects) : nil
            DispatchQueue.main.async {
                // Typing can start or finish while Vision runs without changing the pet's footprint.
                guard self.activityLevel == scanLevel, self.state.checksTextUnderPet,
                      (self.state == .peek ? self.peekOnRightEdge : nil) == layout.peekRight,
                      self.actionEndTime == nil, self.walkTarget == nil,
                      self.window.frame == winFrame, self.avoidText, !self.isDragging,
                      !self.isHiddenForFullscreen, self.presentedReminder == nil else { return }
                self.applyTextAvoidance(blocked: blocked, target: target)
            }
        }
    }

    private func cancelTextAvoidance() {
        guard isEscapingText else { return }
        walkTarget = nil
        textWalkPosition = nil
        if state == .walk {
            setState(typingEndTime == nil ? .idle : .typing, springPop: false)
            scheduleNextIdleSwitch()
        }
    }

    private func applyTextAvoidance(blocked: Bool, target: CGPoint?) {
        // Only dim the content. The window visibility watchdog must keep the panel itself opaque.
        let opacity: CGFloat = blocked && target == nil ? 0.25 : 1
        if petView.alphaValue != opacity {
            petView.alphaValue = opacity
            syncCrossScreenMirror()
        }
        guard let target else { return }
        let wasTyping = state == .typing
        if state != .peek {
            setState(.walk)
            wanderTarget = nil
            skitQueue.removeAll()
        }
        walkTarget = target
        textWalkPosition = window.frame.origin
        if state == .walk, !wasTyping, !activityLevel.isCalm,
           Double.random(in: 0..<1) < 0.35, let q = escapeQuotes.randomElement(), !q.isEmpty {
            showBubble(q, duration: 2.0)
        }
    }

    private func checkIfEscapedTextAsync() {
        guard #available(macOS 14.0, *) else { return }
        guard CGPreflightScreenCaptureAccess(), let screen = NSScreen.main else { return }
        let screenH = screen.frame.height
        let winFrame = window.frame
        let winNum = CGWindowID(window.windowNumber)
        let curPetSize = petSize
        isCheckingText = true

        Task(priority: .utility) {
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
                    self.textWalkPosition = nil
                    self.state = .idle
                    self.nextIdleWalkSwitch = Date().addingTimeInterval(Double.random(in: 15.0...25.0))
                }
            }
        }
    }

    private func checkTextAheadAsync() {
        guard #available(macOS 14.0, *) else { return }
        guard !screenCaptureFailed, CGPreflightScreenCaptureAccess(), let screen = (window.screen ?? NSScreen.main) else { return }
        let sFrame = screen.frame
        let targetDisplayID = displayID(for: screen)
        let winFrame = window.frame
        let winNum = CGWindowID(window.windowNumber)
        let curDir = direction
        let curPetSize = petSize
        isCheckingText = true

        Task(priority: .utility) {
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
                    guard self.avoidText, !self.isDragging, self.state == .walk && self.walkTarget == nil else { return }
                    if self.wanderTarget != nil {
                        self.peekEndTime = nil
                        self.setState(.idle, springPop: false)
                        self.scheduleNextIdleSwitch()
                        return
                    }
                    self.direction *= -1
                    self.petView.faceLeft = self.direction < 0
                }
            }
        }
    }

    @available(macOS 14.0, *)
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

// MARK: - AI Agent Monitor (Codex & Antigravity)

enum AIProviderKind: String, CaseIterable {
    case codex
    case antigravity
    case trae

    var displayName: String {
        switch self {
        case .codex: return "Codex"
        case .antigravity: return "Antigravity"
        case .trae: return "Trae"
        }
    }
}

struct AIQuotaBucket {
    let id: String
    let groupName: String
    let label: String
    let shortLabel: String
    let remainingPercent: Double
    let resetAt: Date?
    let isUnusedWindow: Bool

    var isWindowExpired: Bool {
        guard let r = resetAt else { return false }
        return r <= Date()
    }
}

struct AIRunningSession {
    let provider: AIProviderKind
    let id: String
    let title: String
    let workspace: String
    let model: String
    let phase: String
    let sourceTag: String
    let startedAt: Date
    let updatedAt: Date
}

struct AIRecentCompleted {
    let provider: AIProviderKind
    let id: String
    let title: String
    let completedAt: Date
    var duration: TimeInterval? = nil
}

enum AgyCLIStatus: Equatable {
    case notInstalled
    case ready(path: String, version: String?)
    case notLoggedIn(path: String)
    case error(path: String, message: String)

    var binaryPath: String? {
        switch self {
        case .notInstalled: return nil
        case .ready(let p, _), .notLoggedIn(let p), .error(let p, _): return p
        }
    }
}

enum AgyHookStatus: Equatable {
    case installed
    case notInstalled
    case invalidHooksJson(String)
}

struct AIDailyTokenUsage: Equatable {
    var inputTokens: Int64 = 0
    var cacheReadTokens: Int64 = 0
    var outputTokens: Int64 = 0
    var turns: Int = 0

    var totalTokens: Int64 { inputTokens + cacheReadTokens + outputTokens }
    var hasUsage: Bool { totalTokens > 0 || turns > 0 }

    mutating func add(_ other: AIDailyTokenUsage) {
        inputTokens += other.inputTokens
        cacheReadTokens += other.cacheReadTokens
        outputTokens += other.outputTokens
        turns += other.turns
    }
}

struct CodexSnapshot {
    var hasApp: Bool = false
    var cliPath: String? = nil
    var hasDataDir: Bool = false
    var isProcessRunning: Bool = false
    var planType: String? = nil
    var creditsText: String? = nil
    var buckets: [AIQuotaBucket] = []
    var quotaRecordedAt: Date? = nil
    var runningSessions: [AIRunningSession] = []
    var completedSessions: [String: AIRecentCompleted] = [:]
    var lastCompleted: AIRecentCompleted? { completedSessions.values.max { $0.completedAt < $1.completedAt } }
    var dailyTokens: AIDailyTokenUsage = AIDailyTokenUsage()

    var isInstalled: Bool { hasApp || cliPath != nil || hasDataDir }

    var compactQuotaSummary: String {
        guard let first = buckets.first, !first.isWindowExpired else { return "" }
        let pct = Int(first.remainingPercent.rounded())
        return "\(first.shortLabel)剩 \(pct)%"
    }
}

struct AntigravitySnapshot {
    var hasApp: Bool = false
    var hasDataDir: Bool = false
    var cliStatus: AgyCLIStatus = .notInstalled
    var hookStatus: AgyHookStatus = .notInstalled
    var isProcessRunning: Bool = false
    var buckets: [AIQuotaBucket] = []
    var quotaUpdatedAt: Date? = nil
    var isRefreshingQuota: Bool = false
    var quotaError: String? = nil
    var runningSessions: [AIRunningSession] = []
    var lastCompleted: AIRecentCompleted? = nil
    var dailyTokens: AIDailyTokenUsage = AIDailyTokenUsage()

    var isInstalled: Bool { hasApp || hasDataDir || cliStatus != .notInstalled }

    var compactQuotaSummary: String {
        let geminiBuckets = buckets.filter { $0.groupName.lowercased().contains("gemini") }
        let picked = geminiBuckets.isEmpty ? Array(buckets.prefix(2)) : Array(geminiBuckets.prefix(2))
        guard !picked.isEmpty else { return "" }
        return picked.map { "\($0.shortLabel) \(Int($0.remainingPercent.rounded()))%" }.joined(separator: " · ")
    }
}

struct TraeSnapshot {
    var hasApp: Bool = false
    var cliPath: String? = nil
    var hasDataDir: Bool = false
    var editionLabel: String = ""
    var hookStatus: AgyHookStatus = .notInstalled
    var isProcessRunning: Bool = false
    var runningSessions: [AIRunningSession] = []
    var completedSessions: [String: AIRecentCompleted] = [:]
    var lastCompleted: AIRecentCompleted? { completedSessions.values.max { $0.completedAt < $1.completedAt } }

    var isInstalled: Bool { hasApp || cliPath != nil || hasDataDir }
}

struct AIMonitorSnapshot {
    var codex: CodexSnapshot = CodexSnapshot()
    var antigravity: AntigravitySnapshot = AntigravitySnapshot()
    var trae: TraeSnapshot = TraeSnapshot()
    var lastCheckedAt: Date = Date()

    var hasAnyInstalled: Bool { codex.isInstalled || antigravity.isInstalled || trae.isInstalled }
    var totalRunningCount: Int { codex.runningSessions.count + antigravity.runningSessions.count + trae.runningSessions.count }
}

final class AIAgentMonitor {
    static let agyInstallCommand = "curl -fsSL https://antigravity.google/cli/install.sh | bash"
    static let agyHookKey = "pawdesk-monitor"

    private let scanQueue = DispatchQueue(label: "com.pawdesk.ai.scan", qos: .utility)
    private let quotaQueue = DispatchQueue(label: "com.pawdesk.ai.quota", qos: .utility)

    private(set) var snapshot: AIMonitorSnapshot = AIMonitorSnapshot()
    var onSnapshotChanged: ((AIMonitorSnapshot) -> Void)?
    var onSessionsCompleted: (([(AIProviderKind, String)]) -> Void)?
    var onLowQuotaWarning: ((AIProviderKind, AIQuotaBucket) -> Void)?

    var alertsEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: "aiMonitorAlertsEnabled") == nil { return true }
            return UserDefaults.standard.bool(forKey: "aiMonitorAlertsEnabled")
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "aiMonitorAlertsEnabled")
        }
    }

    private var pollTimer: Timer?
    private var lastEnvCheckTime: Date = .distantPast
    private var lastAgyQuotaFetchTime: Date = .distantPast
    private var isFetchingAgyQuota: Bool = false
    private var cachedAgyVersion: String? = nil
    private var cachedAgyPath: String? = nil

    // Cached Codex session index & rollout parses (mtime + size keyed for near-0% idle CPU)
    private var codexIndexMTime: Date = .distantPast
    private var codexTitleById: [String: String] = [:]
    private struct ParsedCodexFile {
        let mtime: Date
        let size: UInt64
        let sessionId: String
        let cwd: String
        let model: String
        let isRunning: Bool
        let completedAt: Date?
        let duration: TimeInterval?
        let phase: String
        let startedAt: Date
        let quotaRecordedAt: Date?
        let planType: String?
        let creditsText: String?
        let buckets: [AIQuotaBucket]
    }
    private var codexFileCache: [String: ParsedCodexFile] = [:]

    // Cached Antigravity passive transcript parses & throttled brain scan state
    private struct ParsedAgyTranscript {
        let mtime: Date
        let size: UInt64
        let isRunning: Bool
        let title: String
        let model: String
        let phase: String
    }
    private var agyTranscriptCache: [String: ParsedAgyTranscript] = [:]
    private var lastAgyBrainScanTime: Date = .distantPast
    private var cachedAgyPassiveRunning: [String: AIRunningSession] = [:]
    private var cachedAgyPassiveCompleted: AIRecentCompleted? = nil
    private var lastRunningAppNames: [String] = []

    // Cached per-file daily token usage (keyed by local day + mtime + size)
    private struct CachedFileDailyTokens {
        let dayKey: String
        let mtime: Date
        let size: UInt64
        let usage: AIDailyTokenUsage
    }
    private var cachedTokenDayKey: String = ""
    private var codexDailyTokenCache: [String: CachedFileDailyTokens] = [:]
    private var agyDailyTokenCache: [String: CachedFileDailyTokens] = [:]
    private var lastCodexTokenScanTime: Date = .distantPast
    private var lastAgyTokenScanTime: Date = .distantPast
    private var cachedCodexDailyTokens: AIDailyTokenUsage = AIDailyTokenUsage()
    private var cachedAgyDailyTokens: AIDailyTokenUsage = AIDailyTokenUsage()

    // Cached Trae CLI session index
    private var traeIndexMTimeByPath: [String: Date] = [:]
    private var traeTitleById: [String: String] = [:]

    // Cached Antigravity quota state (shared via scanQueue / quotaQueue handoff on main)
    private var cachedAgyBuckets: [AIQuotaBucket] = []
    private var cachedAgyQuotaUpdatedAt: Date? = nil
    private var cachedAgyQuotaError: String? = nil
    private var cachedAgyAuthMissing: Bool = false
    private var hasCompletedInitialScan: Bool = false

    // Completion & low-quota dedup state
    private var prevRunningAgy: [String: (title: String, firstSeen: Date)] = [:]
    private var warnedQuotaKeys: Set<String> = []

    // MARK: - Paths

    static var appSupportDir: String {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.path
            ?? (NSHomeDirectory() + "/Library/Application Support")
        return base + "/PawDesk"
    }

    static var sessionsStoreDir: String {
        appSupportDir + "/agent-sessions"
    }

    static var geminiConfigDir: String {
        NSHomeDirectory() + "/.gemini/config"
    }

    static var geminiHooksJsonPath: String {
        geminiConfigDir + "/hooks.json"
    }

    static var geminiHookScriptPath: String {
        geminiConfigDir + "/pawdesk-agy-hook.sh"
    }

    static var traeHookScriptPath: String {
        appSupportDir + "/pawdesk-trae-hook.sh"
    }

    static func traeHookConfigPaths(forInstall: Bool) -> [String] {
        let fm = FileManager.default
        let home = NSHomeDirectory()
        let hasCN = fm.fileExists(atPath: home + "/.trae-cn")
            || fm.fileExists(atPath: "/Applications/Trae CN.app")
            || fm.fileExists(atPath: home + "/Applications/Trae CN.app")
            || fm.fileExists(atPath: home + "/Library/Application Support/Trae CN")
        let hasGlobal = fm.fileExists(atPath: home + "/.trae")
            || fm.fileExists(atPath: "/Applications/Trae.app")
            || fm.fileExists(atPath: home + "/Applications/Trae.app")
            || fm.fileExists(atPath: home + "/Library/Application Support/Trae")
        var paths: [String] = []
        if hasCN { paths.append(home + "/.trae-cn/hooks.json") }
        if hasGlobal { paths.append(home + "/.trae/hooks.json") }
        if paths.isEmpty && forInstall {
            paths.append(home + "/.trae/hooks.json")
        }
        return paths
    }

    // MARK: - Native CLI Hook Handler (`PawDesk --agy-hook`)

    static func handleAntigravityHookCLI() {
        let inputData = FileHandle.standardInput.readDataToEndOfFile()
        defer {
            if let out = "{}\n".data(using: .utf8) {
                FileHandle.standardOutput.write(out)
            }
        }
        guard !inputData.isEmpty,
              let json = try? JSONSerialization.jsonObject(with: inputData) as? [String: Any] else {
            return
        }
        let rawId = (json["conversationId"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let convId = rawId.isEmpty ? "default" : rawId
        let safeId = convId.replacingOccurrences(of: "[^A-Za-z0-9._-]", with: "_", options: .regularExpression)
        let eventName = (json["hookEventName"] as? String) ?? ""
        let cwd = (json["cwd"] as? String) ?? ((json["workspacePaths"] as? [String])?.first ?? "")
        let modelName = (json["modelName"] as? String) ?? ""
        let lastInput = (json["lastUserInput"] as? String) ?? ""
        let toolName = ((json["toolCall"] as? [String: Any])?["name"] as? String) ?? ""
        let fullyIdle = (json["fullyIdle"] as? Bool) ?? true
        let terminationReason = (json["terminationReason"] as? String) ?? ""

        let nowEpoch = Date().timeIntervalSince1970
        let fm = FileManager.default
        try? fm.createDirectory(atPath: sessionsStoreDir, withIntermediateDirectories: true)
        let outPath = "\(sessionsStoreDir)/agy-\(safeId).json"

        var existingStartedAt = nowEpoch
        var existingStatus = "idle"
        if let prevData = try? Data(contentsOf: URL(fileURLWithPath: outPath)),
           let prevObj = try? JSONSerialization.jsonObject(with: prevData) as? [String: Any] {
            existingStatus = (prevObj["status"] as? String) ?? "idle"
            if let prevStart = prevObj["startedAt"] as? Double, existingStatus == "running" {
                existingStartedAt = prevStart
            }
        }

        let status: String
        let phase: String
        switch eventName {
        case "Stop":
            if fullyIdle {
                status = "idle"
                phase = terminationReason == "ERROR" ? "已结束（出错）" : "已完成"
            } else {
                status = "running"
                phase = "等待后台任务…"
            }
        case "PostToolUse":
            status = "running"
            phase = toolName.isEmpty ? "工具执行完" : "执行 \(toolName)"
        case "PreInvocation":
            status = "running"
            phase = "思考与规划中…"
        case "PostInvocation":
            status = "running"
            phase = "整理结果中…"
        case "SessionStart":
            status = "running"
            phase = "会话启动中…"
        default:
            status = "running"
            phase = "运行中…"
        }

        let startedAt = (status == "running" && existingStatus != "running") ? nowEpoch : existingStartedAt
        let cleanTitle = lastInput
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let titlePreview = cleanTitle.count > 48 ? String(cleanTitle.prefix(48)) + "…" : cleanTitle

        let payload: [String: Any] = [
            "conversationId": convId,
            "event": eventName,
            "status": status,
            "phase": phase,
            "cwd": cwd,
            "modelName": modelName,
            "title": titlePreview,
            "startedAt": startedAt,
            "updatedAt": nowEpoch
        ]
        if let outBytes = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]) {
            try? outBytes.write(to: URL(fileURLWithPath: outPath), options: .atomic)
        }
    }

    // MARK: - Lifecycle

    func start() {
        stop()
        // Self-heal hook script executable path if user already installed hook and moved PawDesk.app
        scanQueue.async { [weak self] in
            self?.selfHealHookScriptIfInstalled()
        }
        refreshNow(includeQuota: true)
        pollTimer = Timer.scheduledTimer(withTimeInterval: 4.0, repeats: true) { [weak self] _ in
            self?.tickPoll()
        }
        if let t = pollTimer {
            RunLoop.main.add(t, forMode: .common)
        }
    }

    func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    private static func snapshotRunningAppNamesOnMain() -> [String] {
        return NSWorkspace.shared.runningApplications.compactMap {
            ($0.localizedName ?? "") + " " + ($0.bundleIdentifier ?? "")
        }
    }

    func refreshNow(includeQuota: Bool) {
        let names = Thread.isMainThread ? Self.snapshotRunningAppNamesOnMain() : nil
        scanQueue.async { [weak self] in
            self?.performScan(forceEnvCheck: true, triggerAgyQuota: includeQuota, runningAppNames: names)
        }
    }

    private func tickPoll() {
        let now = Date()
        let hasAny = snapshot.hasAnyInstalled
        // If neither Codex nor Antigravity is installed, sleep quietly and only re-check environment every 60s
        if !hasAny && now.timeIntervalSince(lastEnvCheckTime) < 60.0 {
            return
        }
        let shouldCheckEnv = now.timeIntervalSince(lastEnvCheckTime) >= 60.0
        let shouldFetchAgyQuota = snapshot.antigravity.cliStatus.binaryPath != nil
            && !isFetchingAgyQuota
            && now.timeIntervalSince(lastAgyQuotaFetchTime) >= 300.0
        let names = Self.snapshotRunningAppNamesOnMain()

        scanQueue.async { [weak self] in
            self?.performScan(forceEnvCheck: shouldCheckEnv, triggerAgyQuota: shouldFetchAgyQuota, runningAppNames: names)
        }
    }

    // MARK: - Hook Installation / Uninstallation

    func installAntigravityHook() -> (ok: Bool, message: String) {
        let fm = FileManager.default
        let configDir = Self.geminiConfigDir
        let hooksPath = Self.geminiHooksJsonPath
        let scriptPath = Self.geminiHookScriptPath

        do {
            try fm.createDirectory(atPath: configDir, withIntermediateDirectories: true)
            try fm.createDirectory(atPath: Self.sessionsStoreDir, withIntermediateDirectories: true)
        } catch {
            return (false, "无法创建配置目录：\(error.localizedDescription)")
        }

        // 1. Write executable wrapper script (points to current PawDesk binary + /Applications fallback)
        if let err = writeHookWrapperScript(to: scriptPath) {
            return (false, err)
        }

        // 2. Safely merge into ~/.gemini/config/hooks.json without touching any existing hooks
        var rootDict: [String: Any] = [:]
        if fm.fileExists(atPath: hooksPath) {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: hooksPath)) else {
                return (false, "无法读取现有的 hooks.json")
            }
            if !data.isEmpty {
                guard let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    return (false, "现有 hooks.json 格式异常，为避免覆盖已取消写入")
                }
                rootDict = parsed
            }
        }

        let handler: [String: Any] = [
            "type": "command",
            "command": "./pawdesk-agy-hook.sh",
            "timeout": 5
        ]
        // Note: intentionally omits PreToolUse so user's Antigravity tool permission prompts are NEVER altered!
        let monitorSpec: [String: Any] = [
            "enabled": true,
            "SessionStart": [handler],
            "PreInvocation": [handler],
            "PostToolUse": [
                [
                    "matcher": "*",
                    "hooks": [handler]
                ]
            ],
            "PostInvocation": [handler],
            "Stop": [handler]
        ]
        rootDict[Self.agyHookKey] = monitorSpec

        do {
            let outData = try JSONSerialization.data(withJSONObject: rootDict, options: [.prettyPrinted, .sortedKeys])
            try outData.write(to: URL(fileURLWithPath: hooksPath), options: .atomic)
            return (true, "已接入 Antigravity 全局实时会话 Hook")
        } catch {
            return (false, "写入 hooks.json 失败：\(error.localizedDescription)")
        }
    }

    func uninstallAntigravityHook() -> (ok: Bool, message: String) {
        let fm = FileManager.default
        let hooksPath = Self.geminiHooksJsonPath
        let scriptPath = Self.geminiHookScriptPath

        if fm.fileExists(atPath: hooksPath),
           let data = try? Data(contentsOf: URL(fileURLWithPath: hooksPath)),
           !data.isEmpty,
           var rootDict = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
            rootDict.removeValue(forKey: Self.agyHookKey)
            do {
                let outData = try JSONSerialization.data(withJSONObject: rootDict, options: [.prettyPrinted, .sortedKeys])
                try outData.write(to: URL(fileURLWithPath: hooksPath), options: .atomic)
            } catch {
                return (false, "更新 hooks.json 失败：\(error.localizedDescription)")
            }
        }
        try? fm.removeItem(atPath: scriptPath)
        if let files = try? fm.contentsOfDirectory(atPath: Self.sessionsStoreDir) {
            for f in files where f.hasPrefix("agy-") && f.hasSuffix(".json") {
                try? fm.removeItem(atPath: "\(Self.sessionsStoreDir)/\(f)")
            }
        }
        return (true, "已卸载 Antigravity 实时 Hook")
    }

    private func writeHookWrapperScript(to scriptPath: String, flag: String = "--agy-hook") -> String? {
        let binPath = Bundle.main.executablePath ?? CommandLine.arguments.first ?? "/Applications/PawDesk.app/Contents/MacOS/PawDesk"
        let escapedBin = binPath.replacingOccurrences(of: "'", with: "'\\''")
        let script = """
        #!/bin/sh
        # Managed by PawDesk AI Agent Monitor
        BIN='\(escapedBin)'
        if [ -x "$BIN" ]; then
          exec "$BIN" \(flag)
        elif [ -x "/Applications/PawDesk.app/Contents/MacOS/PawDesk" ]; then
          exec "/Applications/PawDesk.app/Contents/MacOS/PawDesk" \(flag)
        else
          printf '{}\\n'
          exit 0
        fi
        """
        do {
            try script.write(toFile: scriptPath, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptPath)
            return nil
        } catch {
            return "无法写入 Hook 脚本：\(error.localizedDescription)"
        }
    }

    private func selfHealHookScriptIfInstalled() {
        if checkAntigravityHookStatus() == .installed {
            _ = writeHookWrapperScript(to: Self.geminiHookScriptPath, flag: "--agy-hook")
        }
        if checkTraeHookStatus() == .installed {
            _ = writeHookWrapperScript(to: Self.traeHookScriptPath, flag: "--trae-hook")
        }
    }

    // MARK: - Trae Hook CLI & Installer

    static func handleTraeHookCLI() {
        defer {
            FileHandle.standardOutput.write(Data("{}\n".utf8))
        }
        let stdinData = FileHandle.standardInput.readDataToEndOfFile()
        guard !stdinData.isEmpty,
              let json = try? JSONSerialization.jsonObject(with: stdinData) as? [String: Any] else {
            return
        }

        func firstStr(_ keys: [String]) -> String? {
            for k in keys {
                if let v = json[k] as? String, !v.isEmpty { return v }
            }
            return nil
        }

        let sessionId = firstStr(["session_id", "sessionId", "conversation_id", "conversationId", "thread_id", "threadId"])
            ?? "trae-default"
        let eventName = firstStr(["hook_event_name", "hookEventName", "event", "event_name"]) ?? ""
        let cwd = firstStr(["cwd", "workspace_path", "workspacePath"])
            ?? (json["workspace_paths"] as? [String])?.first
            ?? (json["workspacePaths"] as? [String])?.first
            ?? ""
        let model = firstStr(["model", "model_name", "modelName"]) ?? ""
        var toolName = firstStr(["tool_name", "toolName"]) ?? ""
        if toolName.isEmpty {
            if let tc = json["tool_call"] as? [String: Any], let n = tc["name"] as? String { toolName = n }
            else if let tc = json["toolCall"] as? [String: Any], let n = tc["name"] as? String { toolName = n }
        }
        let rawPrompt = firstStr(["prompt", "user_prompt", "userPrompt", "last_user_input", "lastUserInput"]) ?? ""

        let fm = FileManager.default
        try? fm.createDirectory(atPath: sessionsStoreDir, withIntermediateDirectories: true)
        let safeId = sessionId.replacingOccurrences(of: "[^A-Za-z0-9_-]", with: "_", options: .regularExpression)
        let filePath = "\(sessionsStoreDir)/trae-\(safeId).json"
        let now = Date().timeIntervalSince1970

        var state: [String: Any] = [:]
        if let prevData = try? Data(contentsOf: URL(fileURLWithPath: filePath)),
           let prev = try? JSONSerialization.jsonObject(with: prevData) as? [String: Any] {
            state = prev
        }

        state["sessionId"] = sessionId
        if !cwd.isEmpty { state["cwd"] = cwd }
        if !model.isEmpty { state["modelName"] = model }
        if !rawPrompt.isEmpty {
            let cleaned = rawPrompt
                .replacingOccurrences(of: "\n", with: " ")
                .replacingOccurrences(of: "\r", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleaned.isEmpty {
                state["title"] = String(cleaned.prefix(48))
            }
        }

        let lowered = eventName.lowercased()
        if lowered == "stop" || lowered == "sessionend" || lowered == "session_end" || lowered == "subagentstop" || lowered == "taskcomplete" {
            state["status"] = "idle"
            state["phase"] = "已完成"
        } else {
            if (state["status"] as? String) != "running" || state["startedAt"] == nil {
                state["startedAt"] = now
            }
            state["status"] = "running"
            if lowered == "userpromptsubmit" || lowered == "user_prompt_submit" {
                state["phase"] = "思考中…"
            } else if lowered == "posttooluse" || lowered == "post_tool_use" {
                state["phase"] = toolName.isEmpty ? "执行工具后处理…" : "刚执行 \(toolName)"
            } else if lowered == "sessionstart" || lowered == "session_start" {
                state["phase"] = "会话已启动"
            } else {
                state["phase"] = "运行中…"
            }
        }
        state["updatedAt"] = now
        state["lastEvent"] = eventName

        if let out = try? JSONSerialization.data(withJSONObject: state, options: [.sortedKeys]) {
            try? out.write(to: URL(fileURLWithPath: filePath), options: .atomic)
        }
    }

    private func traeHooksEntryContainsPawDesk(_ entry: Any) -> Bool {
        guard let group = entry as? [String: Any],
              let hooks = group["hooks"] as? [[String: Any]] else { return false }
        return hooks.contains { ($0["command"] as? String)?.contains("pawdesk-trae-hook.sh") == true }
    }

    func checkTraeHookStatus() -> AgyHookStatus {
        let fm = FileManager.default
        let configPaths = Self.traeHookConfigPaths(forInstall: false)
        var sawInstalled = false
        var invalidErr: String? = nil
        for hooksPath in configPaths {
            guard fm.fileExists(atPath: hooksPath) else { continue }
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: hooksPath)),
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                invalidErr = "hooks.json 格式无法解析"
                continue
            }
            if let hooksDict = root["hooks"] as? [String: Any] {
                for (_, val) in hooksDict {
                    if let list = val as? [Any], list.contains(where: { traeHooksEntryContainsPawDesk($0) }) {
                        sawInstalled = true
                        break
                    }
                }
            }
        }
        if sawInstalled && fm.isExecutableFile(atPath: Self.traeHookScriptPath) {
            return .installed
        }
        if let err = invalidErr { return .invalidHooksJson(err) }
        return .notInstalled
    }

    func installTraeHook() -> (ok: Bool, message: String) {
        let fm = FileManager.default
        let scriptPath = Self.traeHookScriptPath
        do {
            try fm.createDirectory(atPath: Self.appSupportDir, withIntermediateDirectories: true)
            try fm.createDirectory(atPath: Self.sessionsStoreDir, withIntermediateDirectories: true)
        } catch {
            return (false, "无法创建 PawDesk 配置目录：\(error.localizedDescription)")
        }
        if let err = writeHookWrapperScript(to: scriptPath, flag: "--trae-hook") {
            return (false, err)
        }

        let escapedScript = scriptPath.replacingOccurrences(of: "'", with: "'\\''")
        let hookGroup: [String: Any] = [
            "matcher": "*",
            "hooks": [
                [
                    "type": "command",
                    "command": "'\(escapedScript)'",
                    "timeout": 3
                ]
            ]
        ]
        let targetEvents = ["SessionStart", "UserPromptSubmit", "PostToolUse", "Stop"]
        let configPaths = Self.traeHookConfigPaths(forInstall: true)

        for hooksPath in configPaths {
            let parentDir = (hooksPath as NSString).deletingLastPathComponent
            do {
                try fm.createDirectory(atPath: parentDir, withIntermediateDirectories: true)
            } catch {
                return (false, "无法创建 Trae 配置目录：\(error.localizedDescription)")
            }
            var rootDict: [String: Any] = ["version": 1]
            if fm.fileExists(atPath: hooksPath) {
                guard let data = try? Data(contentsOf: URL(fileURLWithPath: hooksPath)),
                      let existing = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    return (false, "现有 \((hooksPath as NSString).lastPathComponent) 格式异常，为避免覆盖已停止")
                }
                rootDict = existing
                if rootDict["version"] == nil { rootDict["version"] = 1 }
            }
            var hooksDict = (rootDict["hooks"] as? [String: Any]) ?? [:]
            for ev in targetEvents {
                var list = (hooksDict[ev] as? [Any]) ?? []
                list.removeAll { traeHooksEntryContainsPawDesk($0) }
                list.append(hookGroup)
                hooksDict[ev] = list
            }
            rootDict["hooks"] = hooksDict
            do {
                let out = try JSONSerialization.data(withJSONObject: rootDict, options: [.prettyPrinted, .sortedKeys])
                try out.write(to: URL(fileURLWithPath: hooksPath), options: .atomic)
            } catch {
                return (false, "写入 Trae hooks.json 失败：\(error.localizedDescription)")
            }
        }
        return (true, "已安全接入 Trae 实时会话 Hook")
    }

    func uninstallTraeHook() -> (ok: Bool, message: String) {
        let fm = FileManager.default
        let home = NSHomeDirectory()
        let allPaths = [home + "/.trae-cn/hooks.json", home + "/.trae/hooks.json"]
        for hooksPath in allPaths {
            guard fm.fileExists(atPath: hooksPath),
                  let data = try? Data(contentsOf: URL(fileURLWithPath: hooksPath)),
                  var rootDict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  var hooksDict = rootDict["hooks"] as? [String: Any] else { continue }
            var changed = false
            for (ev, val) in hooksDict {
                guard var list = val as? [Any] else { continue }
                let before = list.count
                list.removeAll { traeHooksEntryContainsPawDesk($0) }
                if list.count != before {
                    changed = true
                    if list.isEmpty {
                        hooksDict.removeValue(forKey: ev)
                    } else {
                        hooksDict[ev] = list
                    }
                }
            }
            if changed {
                rootDict["hooks"] = hooksDict
                do {
                    let out = try JSONSerialization.data(withJSONObject: rootDict, options: [.prettyPrinted, .sortedKeys])
                    try out.write(to: URL(fileURLWithPath: hooksPath), options: .atomic)
                } catch {
                    return (false, "更新 Trae hooks.json 失败：\(error.localizedDescription)")
                }
            }
        }
        try? fm.removeItem(atPath: Self.traeHookScriptPath)
        if let files = try? fm.contentsOfDirectory(atPath: Self.sessionsStoreDir) {
            for f in files where f.hasPrefix("trae-") && f.hasSuffix(".json") {
                try? fm.removeItem(atPath: "\(Self.sessionsStoreDir)/\(f)")
            }
        }
        return (true, "已卸载 Trae 实时 Hook")
    }

    // MARK: - Core Scanning (Runs on scanQueue)

    private func performScan(forceEnvCheck: Bool, triggerAgyQuota: Bool, runningAppNames: [String]? = nil) {
        let now = Date()
        if forceEnvCheck {
            lastEnvCheckTime = now
        }

        if let names = runningAppNames {
            lastRunningAppNames = names
        }
        let runningNames = lastRunningAppNames

        let codexSnap = scanCodex(runningAppNames: runningNames, forceEnvCheck: forceEnvCheck, now: now)
        let agySnap = scanAntigravity(runningAppNames: runningNames, forceEnvCheck: forceEnvCheck, now: now)
        let traeSnap = scanTrae(runningAppNames: runningNames, forceEnvCheck: forceEnvCheck, now: now)

        let combined = AIMonitorSnapshot(codex: codexSnap, antigravity: agySnap, trae: traeSnap, lastCheckedAt: now)

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let completedEvents = self.detectCompletionsAndUpdatePrev(newSnap: combined)
            self.snapshot = combined
            self.onSnapshotChanged?(combined)

            if self.hasCompletedInitialScan {
                self.checkLowQuotaWarnings(for: combined)
                if !completedEvents.isEmpty {
                    self.onSessionsCompleted?(completedEvents)
                }
                if completedEvents.contains(where: { $0.0 == .antigravity }),
                   combined.antigravity.cliStatus.binaryPath != nil,
                   !self.isFetchingAgyQuota,
                   Date().timeIntervalSince(self.lastAgyQuotaFetchTime) >= 35.0 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) { [weak self] in
                        self?.fetchAntigravityQuotaAsync()
                    }
                }
            } else {
                self.hasCompletedInitialScan = true
            }

            if triggerAgyQuota, combined.antigravity.cliStatus.binaryPath != nil {
                self.fetchAntigravityQuotaAsync()
            }
        }
    }

    static func completionMessage(_ sessions: [(AIProviderKind, String)]) -> String {
        if sessions.count == 1, let (provider, title) = sessions.first {
            let shortTitle = title.count > 12 ? String(title.prefix(12)) + "…" : title
            return shortTitle.isEmpty ? "\(provider.displayName) 任务跑完啦 ✅" : "\(provider.displayName)「\(shortTitle)」完工 ✅"
        }
        let names = AIProviderKind.allCases.filter { provider in
            sessions.contains { $0.0 == provider }
        }.map(\.displayName).joined(separator: "、")
        return "\(names) 共 \(sessions.count) 个任务完工 ✅"
    }

    private func detectCompletionsAndUpdatePrev(newSnap: AIMonitorSnapshot) -> [(AIProviderKind, String)] {
        var finished: [(AIProviderKind, String)] = []
        let now = newSnap.lastCheckedAt

        // Match explicit finish events, even when a long task disappeared from the running list.
        func collect(_ completed: [String: AIRecentCompleted], previous: [String: AIRecentCompleted],
                     runningBefore: [AIRunningSession]) {
            for (id, done) in completed {
                guard done.completedAt > (previous[id]?.completedAt ?? .distantPast) else { continue }
                let running = runningBefore.first { $0.id == id }
                // A buffered log can flush after the previous scan's timestamp.
                guard done.completedAt > snapshot.lastCheckedAt ||
                      done.completedAt >= (running?.updatedAt ?? .distantFuture) else { continue }
                if let duration = done.duration, duration < 4.0 { continue }
                finished.append((done.provider, running?.title ?? done.title))
            }
        }
        collect(newSnap.codex.completedSessions, previous: snapshot.codex.completedSessions,
                runningBefore: snapshot.codex.runningSessions)
        collect(newSnap.trae.completedSessions, previous: snapshot.trae.completedSessions,
                runningBefore: snapshot.trae.runningSessions)

        // Antigravity transitions
        let curAgyIds = Set(newSnap.antigravity.runningSessions.map { $0.id })
        for (id, info) in prevRunningAgy where !curAgyIds.contains(id) {
            if now.timeIntervalSince(info.firstSeen) >= 4.0 {
                finished.append((.antigravity, info.title))
            }
        }
        var nextAgy: [String: (title: String, firstSeen: Date)] = [:]
        for s in newSnap.antigravity.runningSessions {
            nextAgy[s.id] = (s.title, prevRunningAgy[s.id]?.firstSeen ?? s.startedAt)
        }
        prevRunningAgy = nextAgy

        return finished
    }

    private func checkLowQuotaWarnings(for snap: AIMonitorSnapshot) {
        let pairs: [(AIProviderKind, [AIQuotaBucket])] = [
            (.codex, snap.codex.buckets),
            (.antigravity, snap.antigravity.buckets)
        ]
        for (provider, buckets) in pairs {
            for b in buckets {
                guard !b.isUnusedWindow, !b.isWindowExpired, b.remainingPercent < 15.0 else { continue }
                let resetKey = b.resetAt.map { String(Int($0.timeIntervalSince1970)) } ?? "none"
                let dedupKey = "\(provider.rawValue):\(b.id):\(resetKey)"
                if !warnedQuotaKeys.contains(dedupKey) {
                    warnedQuotaKeys.insert(dedupKey)
                    onLowQuotaWarning?(provider, b)
                }
            }
        }
    }

    // MARK: - Codex Scanner

    private func resolveBinary(_ name: String, extraCandidates: [String]) -> String? {
        let fm = FileManager.default
        var candidates = extraCandidates
        if let envPath = ProcessInfo.processInfo.environment["PATH"] {
            for dir in envPath.split(separator: ":") {
                candidates.append(String(dir) + "/" + name)
            }
        }
        var seen = Set<String>()
        for path in candidates {
            let expanded = (path as NSString).expandingTildeInPath
            if seen.contains(expanded) { continue }
            seen.insert(expanded)
            if fm.isExecutableFile(atPath: expanded) {
                return expanded
            }
        }
        return nil
    }

    private func scanCodex(runningAppNames: [String], forceEnvCheck: Bool, now: Date) -> CodexSnapshot {
        let fm = FileManager.default
        let home = NSHomeDirectory()
        let codexDir = home + "/.codex"

        var snap = CodexSnapshot()
        snap.hasApp = fm.fileExists(atPath: "/Applications/Codex.app")
            || fm.fileExists(atPath: home + "/Applications/Codex.app")
        snap.cliPath = resolveBinary("codex", extraCandidates: [
            "/opt/homebrew/bin/codex",
            "/usr/local/bin/codex",
            home + "/.local/bin/codex",
            home + "/.npm-global/bin/codex",
            home + "/.volta/bin/codex"
        ])
        snap.hasDataDir = fm.fileExists(atPath: codexDir)
        snap.isProcessRunning = runningAppNames.contains { $0.localizedCaseInsensitiveContains("codex") }

        guard snap.hasDataDir else { return snap }

        loadCodexSessionIndexIfNeeded(path: codexDir + "/session_index.jsonl")

        let sessionsRoot = codexDir + "/sessions"
        let files = rolloutFiles(root: sessionsRoot)
        snap.dailyTokens = computeCodexDailyTokens(files: files, now: now, force: forceEnvCheck)

        var running: [AIRunningSession] = []
        for entry in files.prefix(12) {
            guard let parsed = parseCodexRolloutCached(path: entry.path, mtime: entry.mtime, size: entry.size) else {
                continue
            }
            if let recordedAt = parsed.quotaRecordedAt, recordedAt > (snap.quotaRecordedAt ?? .distantPast) {
                snap.buckets = parsed.buckets
                snap.planType = parsed.planType
                snap.creditsText = parsed.creditsText
                snap.quotaRecordedAt = recordedAt
            }
            let title = codexTitleById[parsed.sessionId]
                ?? (parsed.cwd.isEmpty ? "Codex 会话" : (parsed.cwd as NSString).lastPathComponent)
            let workspace = parsed.cwd.isEmpty ? "" : (parsed.cwd as NSString).lastPathComponent

            if parsed.isRunning && now.timeIntervalSince(parsed.mtime) <= 300.0 {
                running.append(AIRunningSession(
                    provider: .codex,
                    id: parsed.sessionId,
                    title: title,
                    workspace: workspace,
                    model: parsed.model,
                    phase: parsed.phase,
                    sourceTag: "会话日志",
                    startedAt: parsed.startedAt,
                    updatedAt: parsed.mtime
                ))
            } else if let completedAt = parsed.completedAt {
                snap.completedSessions[parsed.sessionId] = AIRecentCompleted(
                    provider: .codex, id: parsed.sessionId, title: title, completedAt: completedAt, duration: parsed.duration
                )
            }
        }

        snap.runningSessions = running.sorted { $0.updatedAt > $1.updatedAt }
        return snap
    }

    private func loadCodexSessionIndexIfNeeded(path: String) {
        let fm = FileManager.default
        guard let attrs = try? fm.attributesOfItem(atPath: path),
              let mtime = attrs[.modificationDate] as? Date,
              mtime != codexIndexMTime else {
            return
        }
        codexIndexMTime = mtime
        guard let content = try? String(contentsOfFile: path, encoding: .utf8) else { return }
        var map: [String: String] = [:]
        for line in content.split(separator: "\n") {
            guard let data = line.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let id = obj["id"] as? String,
                  let name = obj["thread_name"] as? String, !name.isEmpty else { continue }
            map[id] = name
        }
        codexTitleById = map
    }

    private struct RolloutFile {
        let path: String
        let mtime: Date
        let size: UInt64
    }

    // A resumed thread keeps its creation-day directory. Rank files only after visiting all dates.
    private func rolloutFiles(root: String) -> [RolloutFile] {
        let keys: Set<URLResourceKey> = [.contentModificationDateKey, .fileSizeKey]
        guard let entries = FileManager.default.enumerator(
            at: URL(fileURLWithPath: root), includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        ) else { return [] }
        var files: [RolloutFile] = []
        for case let url as URL in entries where url.pathExtension == "jsonl" {
            guard let values = try? url.resourceValues(forKeys: keys),
                  let mtime = values.contentModificationDate, let size = values.fileSize else { continue }
            files.append(RolloutFile(path: url.path, mtime: mtime, size: UInt64(size)))
        }
        return files.sorted { $0.mtime > $1.mtime }
    }

    private func parseCodexRolloutCached(path: String, mtime: Date, size: UInt64) -> ParsedCodexFile? {
        if let cached = codexFileCache[path], cached.mtime == mtime && cached.size == size {
            return cached
        }
        guard let fh = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? fh.close() }

        // Read head for session_meta
        let headData = (try? fh.read(upToCount: 16_384)) ?? Data()
        let fileName = (path as NSString).lastPathComponent
        var sessionId = fileName
        if let range = fileName.range(of: #"[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}"#, options: .regularExpression) {
            sessionId = String(fileName[range])
        }
        var cwd = ""
        var model = ""
        var startedAt = mtime

        if !headData.isEmpty {
            for line in String(decoding: headData, as: UTF8.self).split(separator: "\n").prefix(6) {
                guard let d = line.data(using: .utf8),
                      let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { continue }
                if (obj["type"] as? String) == "session_meta",
                   let payload = obj["payload"] as? [String: Any] {
                    if let sid = (payload["session_id"] as? String) ?? (payload["id"] as? String), !sid.isEmpty {
                        sessionId = sid
                    }
                    if let c = payload["cwd"] as? String { cwd = c }
                    if let m = payload["model"] as? String { model = m }
                    if let ts = payload["timestamp"] as? String, let dt = Self.parseISO8601(ts) {
                        startedAt = dt
                    }
                    break
                }
            }
        }

        // Read tail (up to 160 KB) for latest lifecycle event & rate_limits
        let tailLen: UInt64 = 163_840
        let offset = size > tailLen ? (size - tailLen) : 0
        try? fh.seek(toOffset: offset)
        let tailData = (try? fh.readToEnd()) ?? Data()
        // A byte-range read can start partway through a Chinese character.
        let tailStr = String(decoding: tailData, as: UTF8.self)
        var lines = tailStr.split(separator: "\n", omittingEmptySubsequences: true)
        if offset > 0 && !lines.isEmpty {
            lines.removeFirst() // Drop potentially partial first line
        }

        var lastLifecycleType: String? = nil
        var lastLifecycleSub: String? = nil
        var completedAt: Date?
        var duration: TimeInterval?
        var lastToolName: String = ""
        var lastRateLimits: [String: Any]? = nil
        var quotaRecordedAt: Date?

        for rawLine in lines.reversed() {
            guard let d = rawLine.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { continue }
            let topType = (obj["type"] as? String) ?? ""
            let payload = obj["payload"] as? [String: Any]
            let subType = (payload?["type"] as? String) ?? ""

            if lastRateLimits == nil,
               let rl = (payload?["rate_limits"] ?? obj["rate_limits"]) as? [String: Any],
               (rl["limit_id"] as? String ?? "codex") == "codex",
               ["primary", "secondary"].contains(where: { (rl[$0] as? [String: Any])?["used_percent"] is NSNumber }),
               let timestamp = (obj["timestamp"] ?? payload?["timestamp"]) as? String,
               let date = Self.parseISO8601(timestamp) {
                lastRateLimits = rl
                quotaRecordedAt = date
            }

            if model.isEmpty, let m = payload?["model"] as? String, !m.isEmpty {
                model = m
            }

            if lastLifecycleType == nil {
                let isNoise = topType == "event_msg" && (subType == "token_count" || subType == "thread_settings_applied")
                if !isNoise && (topType == "event_msg" || topType == "response_item") {
                    lastLifecycleType = topType
                    lastLifecycleSub = subType
                    if topType == "event_msg" && subType == "task_complete" {
                        completedAt = (obj["timestamp"] as? String).flatMap(Self.parseISO8601) ?? mtime
                        duration = (payload?["duration_ms"] as? Double).map { $0 / 1000 }
                    }
                    if let nm = payload?["name"] as? String { lastToolName = nm }
                }
            }

            if lastRateLimits != nil && lastLifecycleType != nil {
                break
            }
        }

        let terminalSubtypes: Set<String> = ["task_complete", "turn_aborted", "session_closed", "error"]
        let isTerminal = lastLifecycleType == "event_msg" && terminalSubtypes.contains(lastLifecycleSub ?? "")
        let isRunning = lastLifecycleType != nil && !isTerminal

        let phase: String
        if isRunning {
            switch lastLifecycleSub ?? "" {
            case "function_call", "custom_tool_call":
                phase = lastToolName.isEmpty ? "执行工具中…" : "执行 \(lastToolName)"
            case "reasoning", "agent_reasoning":
                phase = "深度思考中…"
            case "user_message":
                phase = "启动任务中…"
            case "message":
                phase = "输出回复中…"
            default:
                phase = "运行中…"
            }
        } else {
            phase = "空闲"
        }

        var planType: String? = nil
        var creditsText: String? = nil
        var buckets: [AIQuotaBucket] = []
        if let rl = lastRateLimits {
            planType = rl["plan_type"] as? String
            let groupTitle = planType.map { "Codex (\($0.capitalized))" } ?? "Codex"

            if let primary = rl["primary"] as? [String: Any],
               let b = Self.makeCodexBucket(id: "codex-primary", group: groupTitle, dict: primary) {
                buckets.append(b)
            }
            if let secondary = rl["secondary"] as? [String: Any],
               let b = Self.makeCodexBucket(id: "codex-secondary", group: groupTitle, dict: secondary) {
                buckets.append(b)
            }
            if let credits = rl["credits"] as? [String: Any] {
                let unlimited = (credits["unlimited"] as? Bool) ?? false
                let hasCredits = (credits["has_credits"] as? Bool) ?? false
                let balance = (credits["balance"] as? String) ?? ""
                if unlimited {
                    creditsText = "无限额 Credits"
                } else if hasCredits && !balance.isEmpty && balance != "0" {
                    creditsText = "额外余额：\(balance)"
                }
            }
        } else if offset > 0, let previous = codexFileCache[path], size > previous.size {
            // Large tool output can displace the last quota event from the tail.
            quotaRecordedAt = previous.quotaRecordedAt
            planType = previous.planType
            creditsText = previous.creditsText
            buckets = previous.buckets
        }

        let parsed = ParsedCodexFile(
            mtime: mtime,
            size: size,
            sessionId: sessionId,
            cwd: cwd,
            model: model,
            isRunning: isRunning,
            completedAt: completedAt,
            duration: duration,
            phase: phase,
            startedAt: startedAt,
            quotaRecordedAt: quotaRecordedAt,
            planType: planType,
            creditsText: creditsText,
            buckets: buckets
        )
        if codexFileCache.count > 48 { codexFileCache.removeAll() }
        codexFileCache[path] = parsed
        return parsed
    }

    private static func makeCodexBucket(id: String, group: String, dict: [String: Any]) -> AIQuotaBucket? {
        guard let used = (dict["used_percent"] as? NSNumber)?.doubleValue else { return nil }
        let rem = max(0.0, min(100.0, 100.0 - used))
        let mins = (dict["window_minutes"] as? NSNumber)?.intValue ?? 0
        let (label, shortLabel): (String, String) = {
            if mins == 300 { return ("5 小时额度", "5h") }
            if mins == 10080 { return ("7 天周额度", "周额") }
            if mins >= 1440 && mins % 1440 == 0 {
                let d = mins / 1440
                return ("\(d) 天额度", "\(d)d")
            }
            if mins >= 60 && mins % 60 == 0 {
                let h = mins / 60
                return ("\(h) 小时额度", "\(h)h")
            }
            return mins > 0 ? ("\(mins) 分钟额度", "\(mins)m") : ("使用额度", "额度")
        }()
        var resetDate: Date? = nil
        if let epoch = (dict["resets_at"] as? NSNumber)?.doubleValue, epoch > 86_400 {
            resetDate = Date(timeIntervalSince1970: epoch)
        }
        return AIQuotaBucket(
            id: id,
            groupName: group,
            label: label,
            shortLabel: shortLabel,
            remainingPercent: rem,
            resetAt: resetDate,
            isUnusedWindow: false
        )
    }

    // MARK: - Antigravity Scanner & `agy usage --json`

    private func checkAntigravityHookStatus() -> AgyHookStatus {
        let fm = FileManager.default
        let hooksPath = Self.geminiHooksJsonPath
        guard fm.fileExists(atPath: hooksPath),
              let data = try? Data(contentsOf: URL(fileURLWithPath: hooksPath)),
              !data.isEmpty else {
            return .notInstalled
        }
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return .invalidHooksJson("hooks.json 存在语法错误")
        }
        guard let entry = root[Self.agyHookKey] as? [String: Any] else {
            return .notInstalled
        }
        let enabled = (entry["enabled"] as? Bool) ?? true
        if enabled && fm.isExecutableFile(atPath: Self.geminiHookScriptPath) {
            return .installed
        }
        return .notInstalled
    }

    private func scanAntigravity(runningAppNames: [String], forceEnvCheck: Bool, now: Date) -> AntigravitySnapshot {
        let fm = FileManager.default
        let home = NSHomeDirectory()

        var snap = AntigravitySnapshot()
        snap.hasApp = fm.fileExists(atPath: "/Applications/Antigravity.app")
            || fm.fileExists(atPath: home + "/Applications/Antigravity.app")
            || fm.fileExists(atPath: "/Applications/Antigravity IDE.app")
            || fm.fileExists(atPath: home + "/Applications/Antigravity IDE.app")
        snap.hasDataDir = fm.fileExists(atPath: home + "/.gemini/antigravity")
            || fm.fileExists(atPath: home + "/.gemini/antigravity-cli")
            || fm.fileExists(atPath: home + "/.gemini/config")
        snap.isProcessRunning = runningAppNames.contains { $0.localizedCaseInsensitiveContains("antigravity") }
        snap.hookStatus = checkAntigravityHookStatus()

        if forceEnvCheck || cachedAgyPath == nil {
            let resolved = resolveBinary("agy", extraCandidates: [
                home + "/.local/bin/agy",
                "/opt/homebrew/bin/agy",
                "/usr/local/bin/agy",
                home + "/.antigravity/bin/agy"
            ])
            if resolved != cachedAgyPath {
                cachedAgyPath = resolved
                cachedAgyVersion = nil
            }
            if let path = resolved, cachedAgyVersion == nil {
                cachedAgyVersion = readAgyVersionSync(binaryPath: path)
            }
        }

        if let path = cachedAgyPath {
            if cachedAgyAuthMissing {
                snap.cliStatus = .notLoggedIn(path: path)
            } else if let err = cachedAgyQuotaError, cachedAgyBuckets.isEmpty {
                snap.cliStatus = .error(path: path, message: err)
            } else {
                snap.cliStatus = .ready(path: path, version: cachedAgyVersion)
            }
        } else {
            snap.cliStatus = .notInstalled
        }

        snap.buckets = cachedAgyBuckets
        snap.quotaUpdatedAt = cachedAgyQuotaUpdatedAt
        snap.isRefreshingQuota = isFetchingAgyQuota
        snap.quotaError = cachedAgyQuotaError

        // Layer 1: Real-time hook sessions from ~/Library/Application Support/PawDesk/agent-sessions/agy-*.json
        var runningById: [String: AIRunningSession] = [:]
        var latestCompleted: AIRecentCompleted? = nil

        if let files = try? fm.contentsOfDirectory(atPath: Self.sessionsStoreDir) {
            for f in files where f.hasPrefix("agy-") && f.hasSuffix(".json") {
                let p = "\(Self.sessionsStoreDir)/\(f)"
                guard let data = try? Data(contentsOf: URL(fileURLWithPath: p)),
                      let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let convId = obj["conversationId"] as? String else { continue }
                let status = (obj["status"] as? String) ?? "idle"
                let updatedEpoch = (obj["updatedAt"] as? Double) ?? 0
                let startedEpoch = (obj["startedAt"] as? Double) ?? updatedEpoch
                let updatedAt = Date(timeIntervalSince1970: updatedEpoch)
                let startedAt = Date(timeIntervalSince1970: startedEpoch)
                let cwd = (obj["cwd"] as? String) ?? ""
                let ws = cwd.isEmpty ? "" : (cwd as NSString).lastPathComponent
                let rawTitle = (obj["title"] as? String) ?? ""
                let title = !rawTitle.isEmpty ? rawTitle : (!ws.isEmpty ? ws : "Antigravity 会话")
                let model = (obj["modelName"] as? String) ?? ""
                let phase = (obj["phase"] as? String) ?? "运行中…"

                if status == "running" && now.timeIntervalSince(updatedAt) <= 600.0 {
                    runningById[convId] = AIRunningSession(
                        provider: .antigravity,
                        id: convId,
                        title: title,
                        workspace: ws,
                        model: model,
                        phase: phase,
                        sourceTag: "Hook",
                        startedAt: startedAt,
                        updatedAt: updatedAt
                    )
                } else if status == "idle" {
                    if now.timeIntervalSince(updatedAt) > 7 * 86400 {
                        try? fm.removeItem(atPath: p)
                    } else if latestCompleted == nil || updatedAt > latestCompleted!.completedAt {
                        latestCompleted = AIRecentCompleted(
                            provider: .antigravity,
                            id: convId,
                            title: title,
                            completedAt: updatedAt
                        )
                    }
                }
            }
        }

        // Layer 2: Passive fallback on ~/.gemini/antigravity/brain/*/.system_generated/logs/transcript.jsonl
        // When real-time Hook is installed, throttle passive brain directory scan to every 16s to minimize disk stats.
        let brainScanInterval: TimeInterval = (snap.hookStatus == .installed) ? 16.0 : 4.0
        let shouldScanBrain = forceEnvCheck || now.timeIntervalSince(lastAgyBrainScanTime) >= brainScanInterval
        if shouldScanBrain {
            lastAgyBrainScanTime = now
            var passiveRunning: [String: AIRunningSession] = [:]
            var passiveCompleted: AIRecentCompleted? = nil
            let brainRoot = home + "/.gemini/antigravity/brain"
            if fm.fileExists(atPath: brainRoot),
               let convDirs = try? fm.contentsOfDirectory(atPath: brainRoot) {
                for convId in convDirs {
                    if runningById[convId] != nil { continue }
                    let logPath = "\(brainRoot)/\(convId)/.system_generated/logs/transcript.jsonl"
                    guard let attrs = try? fm.attributesOfItem(atPath: logPath),
                          let mtime = attrs[.modificationDate] as? Date else { continue }
                    let age = now.timeIntervalSince(mtime)
                    if age > 240.0 { continue }
                    let sz = (attrs[.size] as? NSNumber)?.uint64Value ?? 0
                    if let passive = parseAntigravityTranscriptTailCached(convId: convId, path: logPath, mtime: mtime, size: sz) {
                        if passive.isRunning {
                            passiveRunning[convId] = AIRunningSession(
                                provider: .antigravity,
                                id: convId,
                                title: passive.title,
                                workspace: "",
                                model: passive.model,
                                phase: passive.phase,
                                sourceTag: "日志",
                                startedAt: mtime,
                                updatedAt: mtime
                            )
                        } else if passiveCompleted == nil || mtime > passiveCompleted!.completedAt {
                            passiveCompleted = AIRecentCompleted(
                                provider: .antigravity,
                                id: convId,
                                title: passive.title,
                                completedAt: mtime
                            )
                        }
                    }
                }
            }
            cachedAgyPassiveRunning = passiveRunning
            cachedAgyPassiveCompleted = passiveCompleted
        }
        for (convId, session) in cachedAgyPassiveRunning where runningById[convId] == nil {
            if now.timeIntervalSince(session.updatedAt) <= 240.0 {
                runningById[convId] = session
            }
        }
        if let pc = cachedAgyPassiveCompleted,
           (latestCompleted == nil || pc.completedAt > latestCompleted!.completedAt) {
            latestCompleted = pc
        }

        snap.runningSessions = Array(runningById.values).sorted { $0.updatedAt > $1.updatedAt }
        snap.lastCompleted = latestCompleted
        snap.dailyTokens = computeAntigravityDailyTokens(brainRoot: home + "/.gemini/antigravity/brain", now: now, force: forceEnvCheck)
        return snap
    }

    // MARK: - Daily Token Usage Aggregators

    private static let tokenDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar.current
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static func localDayKey(for date: Date) -> String {
        tokenDayFormatter.string(from: date)
    }

    private static func int64Value(_ raw: Any?) -> Int64 {
        if let n = raw as? NSNumber { return n.int64Value }
        if let i = raw as? Int64 { return i }
        if let i = raw as? Int { return Int64(i) }
        if let s = raw as? String, let v = Int64(s) { return v }
        return 0
    }

    static func formatTokenCount(_ count: Int64) -> String {
        if count < 1_000 {
            return "\(count)"
        } else if count < 1_000_000 {
            return String(format: "%.1fK", Double(count) / 1_000.0)
        } else {
            return String(format: "%.2fM", Double(count) / 1_000_000.0)
        }
    }

    private func rolloverTokenCachesIfNeeded(dayKey: String) {
        if cachedTokenDayKey != dayKey {
            cachedTokenDayKey = dayKey
            codexDailyTokenCache.removeAll()
            agyDailyTokenCache.removeAll()
            cachedCodexDailyTokens = AIDailyTokenUsage()
            cachedAgyDailyTokens = AIDailyTokenUsage()
            lastCodexTokenScanTime = .distantPast
            lastAgyTokenScanTime = .distantPast
        }
    }

    // MARK: - Trae Scanner (IDE Hook + trae-cli Rollout Logs)

    private func scanTrae(runningAppNames: [String], forceEnvCheck: Bool, now: Date) -> TraeSnapshot {
        let fm = FileManager.default
        let home = NSHomeDirectory()
        var snap = TraeSnapshot()

        let hasCNApp = fm.fileExists(atPath: "/Applications/Trae CN.app") || fm.fileExists(atPath: home + "/Applications/Trae CN.app")
        let hasGlobalApp = fm.fileExists(atPath: "/Applications/Trae.app") || fm.fileExists(atPath: home + "/Applications/Trae.app")
        snap.hasApp = hasCNApp || hasGlobalApp

        snap.cliPath = resolveBinary("trae-cli", extraCandidates: [
            home + "/.local/bin/trae-cli",
            "/opt/homebrew/bin/trae-cli",
            "/usr/local/bin/trae-cli"
        ]) ?? resolveBinary("traex", extraCandidates: [
            home + "/.local/bin/traex",
            "/opt/homebrew/bin/traex",
            "/usr/local/bin/traex"
        ]) ?? resolveBinary("trae-agent", extraCandidates: [
            home + "/.local/bin/trae-agent",
            "/opt/homebrew/bin/trae-agent",
            "/usr/local/bin/trae-agent"
        ]) ?? resolveBinary("trae", extraCandidates: [
            home + "/.local/bin/trae",
            "/opt/homebrew/bin/trae",
            "/usr/local/bin/trae"
        ])

        let hasCNDir = fm.fileExists(atPath: home + "/.trae-cn") || fm.fileExists(atPath: home + "/Library/Application Support/Trae CN")
        let hasGlobalDir = fm.fileExists(atPath: home + "/.trae") || fm.fileExists(atPath: home + "/Library/Application Support/Trae")
        snap.hasDataDir = hasCNDir || hasGlobalDir

        if hasCNApp && hasGlobalApp {
            snap.editionLabel = "CN + 国际版"
        } else if hasCNApp || hasCNDir {
            snap.editionLabel = "CN"
        } else if hasGlobalApp {
            snap.editionLabel = "国际版"
        } else if snap.cliPath != nil {
            snap.editionLabel = "CLI"
        }

        guard snap.isInstalled else { return snap }

        snap.isProcessRunning = runningAppNames.contains { $0.contains("trae") }
        snap.hookStatus = checkTraeHookStatus()

        // Layer 1: Real-time IDE Hook sessions from agent-sessions/trae-*.json
        var runningById: [String: AIRunningSession] = [:]

        if let files = try? fm.contentsOfDirectory(atPath: Self.sessionsStoreDir) {
            for f in files where f.hasPrefix("trae-") && f.hasSuffix(".json") {
                let p = "\(Self.sessionsStoreDir)/\(f)"
                guard let data = try? Data(contentsOf: URL(fileURLWithPath: p)),
                      let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let sid = obj["sessionId"] as? String else { continue }
                let status = (obj["status"] as? String) ?? "idle"
                let updatedEpoch = (obj["updatedAt"] as? Double) ?? 0
                let startedEpoch = (obj["startedAt"] as? Double) ?? updatedEpoch
                let updatedAt = Date(timeIntervalSince1970: updatedEpoch)
                let startedAt = Date(timeIntervalSince1970: startedEpoch)
                let cwd = (obj["cwd"] as? String) ?? ""
                let ws = cwd.isEmpty ? "" : (cwd as NSString).lastPathComponent
                let rawTitle = (obj["title"] as? String) ?? ""
                let title = !rawTitle.isEmpty ? rawTitle : (!ws.isEmpty ? ws : "Trae 会话")
                let model = (obj["modelName"] as? String) ?? ""
                let phase = (obj["phase"] as? String) ?? "运行中…"

                if status == "running" && now.timeIntervalSince(updatedAt) <= 600.0 {
                    runningById[sid] = AIRunningSession(
                        provider: .trae,
                        id: sid,
                        title: title,
                        workspace: ws,
                        model: model,
                        phase: phase,
                        sourceTag: "Hook",
                        startedAt: startedAt,
                        updatedAt: updatedAt
                    )
                } else if status == "idle" {
                    if now.timeIntervalSince(updatedAt) > 7 * 86400 {
                        try? fm.removeItem(atPath: p)
                    } else {
                        snap.completedSessions[sid] = AIRecentCompleted(
                            provider: .trae,
                            id: sid,
                            title: title,
                            completedAt: updatedAt,
                            duration: (obj["startedAt"] as? Double).map { updatedEpoch - $0 }
                        )
                    }
                }
            }
        }

        // Layer 2: Passive trae-cli rollout logs (~/.trae/cli/sessions & ~/.trae-cn/cli/sessions)
        let cliRoots = [home + "/.trae/cli", home + "/.trae-cn/cli"]
        for cliRoot in cliRoots {
            loadTraeSessionIndexIfNeeded(path: cliRoot + "/session_index.jsonl")
            let sRoot = cliRoot + "/sessions"
            if fm.fileExists(atPath: sRoot) {
                for entry in rolloutFiles(root: sRoot).prefix(12) {
                    guard let parsed = parseCodexRolloutCached(path: entry.path, mtime: entry.mtime, size: entry.size) else { continue }
                    if runningById[parsed.sessionId] != nil { continue }
                    let age = now.timeIntervalSince(entry.mtime)
                    let title = traeTitleById[parsed.sessionId]
                        ?? (parsed.cwd.isEmpty ? "Trae CLI 会话" : (parsed.cwd as NSString).lastPathComponent)
                    let ws = parsed.cwd.isEmpty ? "" : (parsed.cwd as NSString).lastPathComponent
                    if parsed.isRunning && age <= 240.0 {
                        runningById[parsed.sessionId] = AIRunningSession(
                            provider: .trae,
                            id: parsed.sessionId,
                            title: title,
                            workspace: ws,
                            model: parsed.model,
                            phase: parsed.phase,
                            sourceTag: "CLI",
                            startedAt: parsed.startedAt,
                            updatedAt: entry.mtime
                        )
                    } else if let completedAt = parsed.completedAt,
                              completedAt > (snap.completedSessions[parsed.sessionId]?.completedAt ?? .distantPast) {
                        snap.completedSessions[parsed.sessionId] = AIRecentCompleted(
                            provider: .trae, id: parsed.sessionId, title: title, completedAt: completedAt, duration: parsed.duration
                        )
                    }
                }
            }
        }

        // Desktop fallback uses stream events, not background model refreshes or database writes.
        if snap.isProcessRunning && runningById.isEmpty {
            let desktopEditions: [(label: String, dir: String)] = [
                ("Trae CN", home + "/Library/Application Support/Trae CN"),
                ("Trae", home + "/Library/Application Support/Trae")
            ]
            for edition in desktopEditions where fm.fileExists(atPath: edition.dir) {
                let events = detectTraeDesktopActivity(label: edition.label, appSupportDir: edition.dir, now: now)
                for (id, done) in events.completed where done.completedAt > (snap.completedSessions[id]?.completedAt ?? .distantPast) {
                    snap.completedSessions[id] = done
                }
                for (id, session) in events.running where session.startedAt > (snap.completedSessions[id]?.completedAt ?? .distantPast) {
                    runningById[id] = session
                }
            }
        }

        snap.runningSessions = Array(runningById.values).sorted { $0.updatedAt > $1.updatedAt }
        return snap
    }

    private struct TraeDesktopEvents {
        var running: [String: AIRunningSession] = [:]
        var completed: [String: AIRecentCompleted] = [:]
    }

    private func detectTraeDesktopActivity(label: String, appSupportDir: String, now: Date) -> TraeDesktopEvents {
        let fm = FileManager.default
        // A background refresh can make an unrelated window's log the newest one.
        let logsRoot = appSupportDir + "/logs"
        var events = TraeDesktopEvents()
        guard let sessionDirs = try? fm.contentsOfDirectory(atPath: logsRoot) else { return events }
        for sessionDir in sessionDirs.filter({ !$0.hasPrefix(".") }).sorted(by: >).prefix(3) {
            let sessionPath = logsRoot + "/" + sessionDir
            guard let subdirs = try? fm.contentsOfDirectory(atPath: sessionPath) else { continue }
            for sub in subdirs where sub.hasPrefix("window") {
                let path = sessionPath + "/" + sub + "/renderer.log"
                guard let attrs = try? fm.attributesOfItem(atPath: path),
                      let modified = attrs[.modificationDate] as? Date,
                      now.timeIntervalSince(modified) <= 600,
                      let fh = FileHandle(forReadingAtPath: path) else { continue }
                defer { try? fh.close() }
                let size = fh.seekToEndOfFile()
                let tailSize: UInt64 = 64 * 1024
                try? fh.seek(toOffset: size > tailSize ? size - tailSize : 0)
                let text = String(decoding: fh.readDataToEndOfFile(), as: UTF8.self)
                let window = Self.parseTraeDesktopEvents(text, label: label, now: now)
                events.running.merge(window.running) { $0.startedAt > $1.startedAt ? $0 : $1 }
                events.completed.merge(window.completed) { $0.completedAt > $1.completedAt ? $0 : $1 }
            }
        }
        return events
    }

    private static func parseTraeDesktopEvents(_ text: String, label: String, now: Date) -> TraeDesktopEvents {
        var events = TraeDesktopEvents()
        let title = "\(label) 桌面会话"
        for line in text.split(separator: "\n") {
            guard line.contains("[trae-chat-core]") else { continue }
            let started = line.contains("[StreamDomainService] Stream started ") ||
                          line.contains("[StreamDomainService] Resuming stream ")
            let done = line.contains("[DoneHandler] Stream done event received ")
            let finalized = line.contains("[StreamDomainService] Stream finalized ")
            guard started || done || finalized,
                  let space = line.firstIndex(of: " "), let time = parseISO8601(String(line[..<space])),
                  let brace = line.firstIndex(of: "{"),
                  let obj = try? JSONSerialization.jsonObject(with: Data(line[brace...].utf8)) as? [String: Any],
                  let id = obj["sessionId"] as? String, !id.isEmpty else { continue }

            if started {
                guard now.timeIntervalSince(time) <= 600 else { continue }
                events.running[id] = AIRunningSession(
                    provider: .trae, id: id, title: title, workspace: "", model: "",
                    phase: "思考 / 生成中…", sourceTag: "日志", startedAt: time, updatedAt: time
                )
            } else {
                let running = events.running.removeValue(forKey: id)
                // Trae also finalizes cancelled streams. Only a successful done event confirms completion.
                if done, obj["status"] as? String == "completed" {
                    events.completed[id] = AIRecentCompleted(
                        provider: .trae, id: id, title: title, completedAt: time,
                        duration: running.map { time.timeIntervalSince($0.startedAt) }
                    )
                }
            }
        }
        return events
    }

    private func loadTraeSessionIndexIfNeeded(path: String) {
        let fm = FileManager.default
        guard let attrs = try? fm.attributesOfItem(atPath: path),
              let mtime = attrs[.modificationDate] as? Date,
              traeIndexMTimeByPath[path] != mtime else {
            return
        }
        traeIndexMTimeByPath[path] = mtime
        guard let content = try? String(contentsOfFile: path, encoding: .utf8) else { return }
        for line in content.split(separator: "\n") {
            guard let data = line.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let id = obj["id"] as? String,
                  let name = obj["thread_name"] as? String, !name.isEmpty else { continue }
            traeTitleById[id] = name
        }
    }

    private func computeCodexDailyTokens(files: [RolloutFile], now: Date, force: Bool) -> AIDailyTokenUsage {
        let startOfToday = Calendar.current.startOfDay(for: now)
        let dayKey = Self.localDayKey(for: now)
        rolloverTokenCachesIfNeeded(dayKey: dayKey)
        if !force && now.timeIntervalSince(lastCodexTokenScanTime) < 12.0 {
            return cachedCodexDailyTokens
        }
        lastCodexTokenScanTime = now

        var total = AIDailyTokenUsage()
        for entry in files.prefix(while: { $0.mtime >= startOfToday }) {
            if let hit = codexDailyTokenCache[entry.path],
               hit.dayKey == dayKey && hit.mtime == entry.mtime && hit.size == entry.size {
                total.add(hit.usage)
                continue
            }
            let u = parseCodexFileDailyTokens(path: entry.path, startOfToday: startOfToday)
            codexDailyTokenCache[entry.path] = CachedFileDailyTokens(dayKey: dayKey, mtime: entry.mtime, size: entry.size, usage: u)
            total.add(u)
        }
        cachedCodexDailyTokens = total
        return total
    }

    private func parseCodexFileDailyTokens(path: String, startOfToday: Date) -> AIDailyTokenUsage {
        // Skip large messages and tool output before decoding JSON on the quota scan queue.
        guard let file = fopen(path, "r") else { return AIDailyTokenUsage() }
        var buffer: UnsafeMutablePointer<CChar>?
        var capacity = 0
        defer { free(buffer); fclose(file) }
        var usage = AIDailyTokenUsage()
        var prevTotalIn: Int64 = 0
        var prevTotalCached: Int64 = 0
        var prevTotalOut: Int64 = 0
        var sawCumulative = false

        while true {
            let length = getline(&buffer, &capacity, file)
            guard length > 0, let line = buffer else { break }
            guard strstr(line, "\"token_count\"") != nil || strstr(line, "\"token_usage_record\"") != nil else { continue }
            let data = Data(bytes: line, count: length)
            guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }
            let topType = (obj["type"] as? String) ?? ""
            let payload = obj["payload"] as? [String: Any]
            let subType = (payload?["type"] as? String) ?? ""
            let tsStr = (obj["timestamp"] as? String) ?? (payload?["timestamp"] as? String)
            let eventDate = tsStr.flatMap { Self.parseISO8601($0) }
            let isToday = eventDate.map { $0 >= startOfToday } ?? true

            if topType == "event_msg" && subType == "token_count",
               let info = payload?["info"] as? [String: Any] {
                if let tot = info["total_token_usage"] as? [String: Any] {
                    sawCumulative = true
                    let curIn = Self.int64Value(tot["input_tokens"])
                    let curCached = Self.int64Value(tot["cached_input_tokens"] ?? tot["cache_read_tokens"])
                    let curOut = Self.int64Value(tot["output_tokens"])
                    let dIn = max(0, curIn - prevTotalIn)
                    let dCached = max(0, curCached - prevTotalCached)
                    let dOut = max(0, curOut - prevTotalOut)
                    if dIn + dOut > 0 {
                        prevTotalIn = max(prevTotalIn, curIn)
                        prevTotalCached = max(prevTotalCached, curCached)
                        prevTotalOut = max(prevTotalOut, curOut)
                        if isToday {
                            usage.inputTokens += max(0, dIn - dCached)
                            usage.cacheReadTokens += dCached
                            usage.outputTokens += dOut
                            usage.turns += 1
                        }
                    }
                } else if !sawCumulative, let last = info["last_token_usage"] as? [String: Any], isToday {
                    let curIn = Self.int64Value(last["input_tokens"])
                    let curCached = Self.int64Value(last["cached_input_tokens"] ?? last["cache_read_tokens"])
                    let curOut = Self.int64Value(last["output_tokens"])
                    if curIn + curOut > 0 {
                        usage.inputTokens += max(0, curIn - curCached)
                        usage.cacheReadTokens += curCached
                        usage.outputTokens += curOut
                        usage.turns += 1
                    }
                }
            } else if topType == "token_usage_record" && isToday {
                let src = payload ?? obj
                let curIn = Self.int64Value(src["input_tokens"])
                let curCached = Self.int64Value(src["cached_input_tokens"] ?? src["cache_read_tokens"])
                let curOut = Self.int64Value(src["output_tokens"])
                if curIn + curOut > 0 {
                    usage.inputTokens += max(0, curIn - curCached)
                    usage.cacheReadTokens += curCached
                    usage.outputTokens += curOut
                    usage.turns += 1
                }
            }
        }
        return usage
    }

    private func computeAntigravityDailyTokens(brainRoot: String, now: Date, force: Bool) -> AIDailyTokenUsage {
        let startOfToday = Calendar.current.startOfDay(for: now)
        let dayKey = Self.localDayKey(for: now)
        rolloverTokenCachesIfNeeded(dayKey: dayKey)
        if !force && now.timeIntervalSince(lastAgyTokenScanTime) < 12.0 {
            return cachedAgyDailyTokens
        }
        lastAgyTokenScanTime = now

        let fm = FileManager.default
        guard fm.fileExists(atPath: brainRoot),
              let convDirs = try? fm.contentsOfDirectory(atPath: brainRoot) else {
            cachedAgyDailyTokens = AIDailyTokenUsage()
            return cachedAgyDailyTokens
        }

        var total = AIDailyTokenUsage()
        for convId in convDirs {
            let logPath = "\(brainRoot)/\(convId)/.system_generated/logs/transcript.jsonl"
            guard let attrs = try? fm.attributesOfItem(atPath: logPath),
                  let mt = attrs[.modificationDate] as? Date,
                  mt >= startOfToday else { continue }
            let sz = (attrs[.size] as? NSNumber)?.uint64Value ?? 0
            if let hit = agyDailyTokenCache[logPath],
               hit.dayKey == dayKey && hit.mtime == mt && hit.size == sz {
                total.add(hit.usage)
                continue
            }
            let u = parseAntigravityFileDailyTokens(path: logPath, startOfToday: startOfToday)
            agyDailyTokenCache[logPath] = CachedFileDailyTokens(dayKey: dayKey, mtime: mt, size: sz, usage: u)
            total.add(u)
        }
        cachedAgyDailyTokens = total
        return total
    }

    private func parseAntigravityFileDailyTokens(path: String, startOfToday: Date) -> AIDailyTokenUsage {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
              let text = String(data: data, encoding: .utf8) else {
            return AIDailyTokenUsage()
        }
        var usage = AIDailyTokenUsage()
        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: true) {
            guard rawLine.contains("input_tokens") || rawLine.contains("output_tokens") else { continue }
            guard let d = rawLine.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { continue }
            if let tsStr = obj["created_at"] as? String,
               let dt = Self.parseISO8601(tsStr),
               dt < startOfToday {
                continue
            }
            let inTok = Self.int64Value(obj["input_tokens"]) + Self.int64Value(obj["cache_creation_tokens"])
            let cacheTok = Self.int64Value(obj["cache_read_tokens"])
            let outTok = Self.int64Value(obj["output_tokens"])
            if inTok + cacheTok + outTok > 0 {
                usage.inputTokens += inTok
                usage.cacheReadTokens += cacheTok
                usage.outputTokens += outTok
                usage.turns += 1
            }
        }
        return usage
    }

    private func parseAntigravityTranscriptTailCached(convId: String, path: String, mtime: Date, size: UInt64) -> ParsedAgyTranscript? {
        if let cached = agyTranscriptCache[path], cached.mtime == mtime && cached.size == size {
            return cached
        }
        guard let raw = parseAntigravityTranscriptTail(convId: convId, path: path, mtime: mtime, size: size) else {
            return nil
        }
        let parsed = ParsedAgyTranscript(
            mtime: mtime,
            size: size,
            isRunning: raw.isRunning,
            title: raw.title,
            model: raw.model,
            phase: raw.phase
        )
        if agyTranscriptCache.count > 48 { agyTranscriptCache.removeAll() }
        agyTranscriptCache[path] = parsed
        return parsed
    }

    private func parseAntigravityTranscriptTail(convId: String, path: String, mtime: Date, size: UInt64) -> (isRunning: Bool, title: String, model: String, phase: String)? {
        guard let fh = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? fh.close() }
        let tailLen: UInt64 = 49_152
        let offset = size > tailLen ? (size - tailLen) : 0
        try? fh.seek(toOffset: offset)
        let data = (try? fh.readToEnd()) ?? Data()
        let str = String(data: data, encoding: .utf8) ?? ""
        var lines = str.split(separator: "\n", omittingEmptySubsequences: true)
        if offset > 0 && !lines.isEmpty { lines.removeFirst() }

        var lastObj: [String: Any]? = nil
        var recentUserInput: String = ""
        func cleanTranscriptPrompt(_ rawText: String) -> String {
            var s = rawText
            if let r1 = s.range(of: "<USER_REQUEST>"), let r2 = s.range(of: "</USER_REQUEST>", range: r1.upperBound..<s.endIndex) {
                s = String(s[r1.upperBound..<r2.lowerBound])
            }
            return s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        for raw in lines.reversed() {
            guard let d = raw.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { continue }
            if lastObj == nil { lastObj = obj }
            if recentUserInput.isEmpty && (obj["type"] as? String) == "USER_INPUT",
               let txt = obj["content"] as? String, !txt.isEmpty {
                recentUserInput = cleanTranscriptPrompt(txt)
            }
            if lastObj != nil && !recentUserInput.isEmpty { break }
        }
        if recentUserInput.isEmpty && offset > 0 {
            try? fh.seek(toOffset: 0)
            let headData = (try? fh.read(upToCount: 8192)) ?? Data()
            if let headStr = String(data: headData, encoding: .utf8) {
                for raw in headStr.split(separator: "\n", omittingEmptySubsequences: true).prefix(4) {
                    guard let d = raw.data(using: .utf8),
                          let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                          (obj["type"] as? String) == "USER_INPUT",
                          let txt = obj["content"] as? String, !txt.isEmpty else { continue }
                    recentUserInput = cleanTranscriptPrompt(txt)
                    if !recentUserInput.isEmpty { break }
                }
            }
        }
        guard let last = lastObj else { return nil }
        let t = (last["type"] as? String) ?? ""
        let st = (last["status"] as? String) ?? ""
        let toolCalls = last["tool_calls"] as? [[String: Any]] ?? []
        let model = (last["model"] as? String) ?? ""

        let isFinished = (t == "PLANNER_RESPONSE" && st == "DONE" && toolCalls.isEmpty)
        let isRunning = !isFinished
        let phase: String
        if let firstTool = toolCalls.first?["name"] as? String, !firstTool.isEmpty {
            phase = "执行 \(firstTool)"
        } else if t == "GENERIC" {
            phase = "处理工具结果…"
        } else if t == "USER_INPUT" {
            phase = "思考中…"
        } else if isRunning {
            phase = "生成回复中…"
        } else {
            phase = "空闲"
        }
        let shortId = String(convId.prefix(8))
        let title = recentUserInput.isEmpty ? "会话 \(shortId)" : (recentUserInput.count > 36 ? String(recentUserInput.prefix(36)) + "…" : recentUserInput)
        return (isRunning, title, model, phase)
    }

    private func readAgyVersionSync(binaryPath: String) -> String? {
        let res = runProcessWithTimeout(executable: binaryPath, arguments: ["--version"], timeout: 4.0)
        guard res.exitCode == 0 else { return nil }
        let trimmed = res.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed.components(separatedBy: .newlines).first
    }

    private func fetchAntigravityQuotaAsync() {
        guard !isFetchingAgyQuota, let path = cachedAgyPath else { return }
        isFetchingAgyQuota = true
        lastAgyQuotaFetchTime = Date()
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.snapshot.antigravity.isRefreshingQuota = true
            self.onSnapshotChanged?(self.snapshot)
        }

        quotaQueue.async { [weak self] in
            guard let self = self else { return }
            let res = self.runProcessWithTimeout(executable: path, arguments: ["usage", "--json"], timeout: 25.0)
            let parsed = Self.parseAgyUsageOutput(stdout: res.stdout, stderr: res.stderr, exitCode: res.exitCode, timedOut: res.timedOut)

            self.scanQueue.async { [weak self] in
                guard let self = self else { return }
                self.isFetchingAgyQuota = false
                if let buckets = parsed.buckets {
                    self.cachedAgyBuckets = buckets
                    self.cachedAgyQuotaUpdatedAt = Date()
                    self.cachedAgyQuotaError = nil
                    self.cachedAgyAuthMissing = false
                } else {
                    self.cachedAgyAuthMissing = parsed.notLoggedIn
                    self.cachedAgyQuotaError = parsed.errorMessage
                }
                self.performScan(forceEnvCheck: false, triggerAgyQuota: false)
            }
        }
    }

    private static func parseAgyUsageOutput(stdout: String, stderr: String, exitCode: Int32, timedOut: Bool) -> (buckets: [AIQuotaBucket]?, notLoggedIn: Bool, errorMessage: String?) {
        if timedOut {
            return (nil, false, "查询超时（25s），请稍后重试")
        }
        let combinedLower = (stdout + "\n" + stderr).lowercased()
        if combinedLower.contains("not logged in")
            || combinedLower.contains("unauthenticated")
            || combinedLower.contains("authenticate")
            || combinedLower.contains("please login")
            || combinedLower.contains("sign in") {
            return (nil, true, "请先在终端运行 agy 完成登录")
        }
        guard let startIdx = stdout.firstIndex(of: "{"),
              let endIdx = stdout.lastIndex(of: "}"),
              startIdx <= endIdx else {
            let msg = exitCode != 0 ? "agy usage 返回错误 (code \(exitCode))" : "未解析到有效 JSON 响应"
            return (nil, false, msg)
        }
        let jsonSlice = String(stdout[startIdx...endIdx])
        guard let data = jsonSlice.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let cmd = root["command"] as? [String: Any],
              let cmdData = cmd["data"] as? [String: Any],
              let groups = cmdData["groups"] as? [[String: Any]] else {
            return (nil, false, "额度返回结构已变更或为空")
        }

        var out: [AIQuotaBucket] = []
        for g in groups {
            let groupName = (g["name"] as? String) ?? "Models"
            let rawBuckets = (g["buckets"] as? [[String: Any]]) ?? []
            // Show 5h first, then weekly
            let sortedBuckets = rawBuckets.sorted { a, b in
                let wa = (a["window"] as? String) ?? ""
                let wb = (b["window"] as? String) ?? ""
                if wa == "5h" && wb != "5h" { return true }
                if wb == "5h" && wa != "5h" { return false }
                return wa < wb
            }
            for b in sortedBuckets {
                let bid = (b["id"] as? String) ?? UUID().uuidString
                let window = (b["window"] as? String) ?? ""
                let frac = (b["remaining_fraction"] as? NSNumber)?.doubleValue ?? 0.0
                let remPct = max(0.0, min(100.0, frac * 100.0))
                let resetStr = (b["reset_time"] as? String) ?? ""
                let isEpochZero = resetStr.hasPrefix("1970-") || resetStr.isEmpty
                let resetAt = isEpochZero ? nil : parseISO8601(resetStr)

                let (label, shortLabel): (String, String) = {
                    if window == "5h" { return ("5 小时额度", "5h") }
                    if window == "weekly" { return ("周额度", "周") }
                    return ((b["name"] as? String) ?? window, window.isEmpty ? "额度" : window)
                }()
                out.append(AIQuotaBucket(
                    id: bid,
                    groupName: groupName,
                    label: label,
                    shortLabel: shortLabel,
                    remainingPercent: remPct,
                    resetAt: resetAt,
                    isUnusedWindow: isEpochZero && remPct >= 99.9
                ))
            }
        }
        return (out, false, nil)
    }

    private func runProcessWithTimeout(executable: String, arguments: [String], timeout: TimeInterval) -> (stdout: String, stderr: String, exitCode: Int32, timedOut: Bool) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = arguments

        var env = ProcessInfo.processInfo.environment
        let home = NSHomeDirectory()
        env["HOME"] = home
        let basePath = env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
        env["PATH"] = "\(home)/.local/bin:/opt/homebrew/bin:/usr/local/bin:\(basePath)"
        proc.environment = env

        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        let lock = NSLock()
        var outData = Data()
        var errData = Data()

        outPipe.fileHandleForReading.readabilityHandler = { fh in
            let chunk = fh.availableData
            if !chunk.isEmpty {
                lock.lock(); outData.append(chunk); lock.unlock()
            }
        }
        errPipe.fileHandleForReading.readabilityHandler = { fh in
            let chunk = fh.availableData
            if !chunk.isEmpty {
                lock.lock(); errData.append(chunk); lock.unlock()
            }
        }

        let sem = DispatchSemaphore(value: 0)
        proc.terminationHandler = { _ in sem.signal() }

        do {
            try proc.run()
        } catch {
            outPipe.fileHandleForReading.readabilityHandler = nil
            errPipe.fileHandleForReading.readabilityHandler = nil
            return ("", error.localizedDescription, -1, false)
        }

        let timedOut = (sem.wait(timeout: .now() + timeout) == .timedOut)
        if timedOut && proc.isRunning {
            proc.terminate()
            if sem.wait(timeout: .now() + 1.5) == .timedOut && proc.isRunning {
                let pid = proc.processIdentifier
                if pid > 0 {
                    kill(pid, SIGKILL)
                    _ = sem.wait(timeout: .now() + 0.5)
                }
            }
        }
        outPipe.fileHandleForReading.readabilityHandler = nil
        errPipe.fileHandleForReading.readabilityHandler = nil
        if !proc.isRunning {
            let remOut = outPipe.fileHandleForReading.readDataToEndOfFile()
            let remErr = errPipe.fileHandleForReading.readDataToEndOfFile()
            lock.lock()
            outData.append(remOut)
            errData.append(remErr)
            lock.unlock()
        }

        lock.lock()
        let stdout = String(data: outData, encoding: .utf8) ?? ""
        let stderr = String(data: errData, encoding: .utf8) ?? ""
        lock.unlock()
        let exitCode: Int32 = proc.isRunning ? -1 : proc.terminationStatus
        return (stdout, stderr, exitCode, timedOut)
    }

    // MARK: - Formatting Helpers

    private static let isoLock = NSLock()
    private static let isoFormatterFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let isoFormatterBasic: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func parseISO8601(_ str: String) -> Date? {
        isoLock.lock()
        defer { isoLock.unlock() }
        if let d = isoFormatterFractional.date(from: str) { return d }
        return isoFormatterBasic.date(from: str)
    }

    static func formatCountdown(to date: Date?) -> String {
        guard let date = date else { return "尚未使用" }
        let sec = Int(date.timeIntervalSinceNow)
        if sec <= 0 { return "窗口已刷新" }
        let days = sec / 86400
        let hours = (sec % 86400) / 3600
        let mins = (sec % 3600) / 60
        if days > 0 { return "\(days) 天 \(hours) 小时后重置" }
        if hours > 0 { return "\(hours) 小时 \(mins) 分钟后重置" }
        return "\(max(1, mins)) 分钟后重置"
    }

    static func formatRelativeAgo(_ date: Date?) -> String {
        guard let date = date else { return "未更新" }
        let sec = max(0, Int(Date().timeIntervalSince(date)))
        if sec < 15 { return "刚刚" }
        if sec < 60 { return "\(sec) 秒前" }
        let mins = sec / 60
        if mins < 60 { return "\(mins) 分钟前" }
        let hours = mins / 60
        if hours < 24 { return "\(hours) 小时前" }
        return "\(hours / 24) 天前"
    }

    static func formatElapsed(since start: Date) -> String {
        let sec = max(1, Int(Date().timeIntervalSince(start)))
        if sec < 60 { return "\(sec)s" }
        let mins = sec / 60
        if mins < 60 { return "\(mins)m\(sec % 60)s" }
        return "\(mins / 60)h\(mins % 60)m"
    }

    // CLI diagnostic helper (`PawDesk --ai-monitor-dump`)
    static func runDiagnosticDumpAndExit() {
        let mon = AIAgentMonitor()
        var dumped = false
        var sawAgyFetchStart = false
        mon.onSnapshotChanged = { snap in
            if snap.antigravity.isRefreshingQuota {
                sawAgyFetchStart = true
                return
            }
            let needsAgyQuota = (snap.antigravity.cliStatus.binaryPath != nil)
            if needsAgyQuota && !sawAgyFetchStart && snap.antigravity.quotaUpdatedAt == nil && snap.antigravity.quotaError == nil {
                return
            }
            if !dumped {
                dumped = true
                print("=== PawDesk AI Agent Monitor Diagnostic ===")
                print("Codex: installed=\(snap.codex.isInstalled) app=\(snap.codex.hasApp) cli=\(snap.codex.cliPath ?? "nil") dir=\(snap.codex.hasDataDir) running=\(snap.codex.runningSessions.count)")
                for b in snap.codex.buckets {
                    print("  [Codex Quota] \(b.groupName) \(b.label): \(String(format: "%.1f", b.remainingPercent))% (\(formatCountdown(to: b.resetAt)))")
                }
                for s in snap.codex.runningSessions {
                    print("  [Codex Active] \(s.title) | \(s.phase) | \(s.sourceTag)")
                }
                if let lc = snap.codex.lastCompleted {
                    print("  [Codex LastDone] \(lc.title) (\(formatRelativeAgo(lc.completedAt)))")
                }
                print("Antigravity: installed=\(snap.antigravity.isInstalled) app=\(snap.antigravity.hasApp) dir=\(snap.antigravity.hasDataDir) cli=\(snap.antigravity.cliStatus) hook=\(snap.antigravity.hookStatus) running=\(snap.antigravity.runningSessions.count)")
                for b in snap.antigravity.buckets {
                    print("  [Agy Quota] \(b.groupName) \(b.label): \(String(format: "%.1f", b.remainingPercent))% (\(b.isUnusedWindow ? "尚未使用" : formatCountdown(to: b.resetAt)))")
                }
                for s in snap.antigravity.runningSessions {
                    print("  [Agy Active] \(s.title) | \(s.phase) | \(s.sourceTag)")
                }
                if let lc = snap.antigravity.lastCompleted {
                    print("  [Agy LastDone] \(lc.title) (\(formatRelativeAgo(lc.completedAt)))")
                }
                print("Trae: installed=\(snap.trae.isInstalled) app=\(snap.trae.hasApp) edition=\(snap.trae.editionLabel) cli=\(snap.trae.cliPath ?? "nil") dir=\(snap.trae.hasDataDir) hook=\(snap.trae.hookStatus) running=\(snap.trae.runningSessions.count)")
                for s in snap.trae.runningSessions {
                    print("  [Trae Active] \(s.title) | \(s.phase) | \(s.sourceTag)")
                }
                if let lc = snap.trae.lastCompleted {
                    print("  [Trae LastDone] \(lc.title) (\(formatRelativeAgo(lc.completedAt)))")
                }
            }
        }
        mon.refreshNow(includeQuota: true)
        let deadline = Date().addingTimeInterval(30.0)
        while !dumped && Date() < deadline {
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.1))
        }
        exit(dumped ? 0 : 1)
    }
}

// MARK: - AI Agent Monitor Floating Dashboard UI

private final class FlippedStackContainerView: NSView {
    override var isFlipped: Bool { true }
}

private final class AIQuotaProgressBar: NSView {
    private let fraction: CGFloat
    private let fillColor: NSColor

    init(percent: Double, isUnused: Bool, isExpired: Bool) {
        self.fraction = CGFloat(max(0.0, min(100.0, percent)) / 100.0)
        if isExpired {
            self.fillColor = NSColor.systemGray
        } else if isUnused {
            self.fillColor = NSColor.systemTeal.withAlphaComponent(0.75)
        } else if percent < 15.0 {
            self.fillColor = NSColor.systemRed
        } else if percent < 35.0 {
            self.fillColor = NSColor.systemOrange
        } else {
            self.fillColor = NSColor.systemGreen
        }
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(equalToConstant: 7).isActive = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let track = NSBezierPath(roundedRect: bounds, xRadius: 3.5, yRadius: 3.5)
        NSColor.labelColor.withAlphaComponent(0.10).setFill()
        track.fill()

        if fraction > 0.005 {
            let fillW = max(6.0, bounds.width * fraction)
            let fillRect = NSRect(x: 0, y: 0, width: min(bounds.width, fillW), height: bounds.height)
            let bar = NSBezierPath(roundedRect: fillRect, xRadius: 3.5, yRadius: 3.5)
            fillColor.setFill()
            bar.fill()
        }
    }
}

final class AIMonitorPanelController: NSObject, NSWindowDelegate {
    private let monitor: AIAgentMonitor
    private let hideInScreenShareProvider: () -> Bool
    private let onToast: (String) -> Void

    private var window: NSWindow?
    private var rootStack: NSStackView?
    private var scrollDocView: FlippedStackContainerView?
    private var headerBadgeLabel: NSTextField?
    private var refreshButton: NSButton?
    private var alertsCheckbox: NSButton?

    init(monitor: AIAgentMonitor, hideInScreenShare: @escaping () -> Bool, onToast: @escaping (String) -> Void) {
        self.monitor = monitor
        self.hideInScreenShareProvider = hideInScreenShare
        self.onToast = onToast
        super.init()
    }

    func showPanel() {
        if window == nil {
            buildWindow()
        }
        applyScreenSharePrivacy(hideInScreenShareProvider())
        update(snapshot: monitor.snapshot)
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func applyScreenSharePrivacy(_ hide: Bool) {
        window?.sharingType = hide ? .none : .readOnly
    }

    private func buildWindow() {
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 472, height: 560),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        win.title = "PawDesk · AI 助手额度与会话监控"
        win.isReleasedWhenClosed = false
        win.delegate = self
        win.center()
        win.sharingType = hideInScreenShareProvider() ? .none : .readOnly

        let content = NSView(frame: NSRect(x: 0, y: 0, width: 472, height: 560))
        win.contentView = content

        // Top Header Bar
        let header = NSView()
        header.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(header)

        let titleLbl = NSTextField(labelWithString: "⚡ AI 助手状态与额度")
        titleLbl.font = NSFont.systemFont(ofSize: 16, weight: .bold)
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(titleLbl)

        let badge = NSTextField(labelWithString: "检测中…")
        badge.font = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        badge.textColor = .secondaryLabelColor
        badge.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(badge)
        self.headerBadgeLabel = badge

        let refreshBtn = NSButton(title: "刷新", target: self, action: #selector(onRefreshClicked))
        refreshBtn.bezelStyle = .rounded
        refreshBtn.controlSize = .small
        refreshBtn.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(refreshBtn)
        self.refreshButton = refreshBtn

        let alertToggle = NSButton(checkboxWithTitle: "桌宠联动提醒", target: self, action: #selector(onToggleAlertsClicked))
        alertToggle.controlSize = .small
        alertToggle.font = NSFont.systemFont(ofSize: 11.5)
        alertToggle.state = monitor.alertsEnabled ? .on : .off
        alertToggle.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(alertToggle)
        self.alertsCheckbox = alertToggle

        let sep = NSBox()
        sep.boxType = .separator
        sep.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(sep)

        // Scrollable Cards Area
        let scroll = NSScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        content.addSubview(scroll)

        let doc = FlippedStackContainerView()
        doc.translatesAutoresizingMaskIntoConstraints = false
        scroll.documentView = doc
        self.scrollDocView = doc

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 14, left: 16, bottom: 16, right: 16)
        stack.translatesAutoresizingMaskIntoConstraints = false
        doc.addSubview(stack)
        self.rootStack = stack

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: content.topAnchor, constant: 12),
            header.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            header.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),

            titleLbl.topAnchor.constraint(equalTo: header.topAnchor),
            titleLbl.leadingAnchor.constraint(equalTo: header.leadingAnchor),

            badge.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 3),
            badge.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            badge.bottomAnchor.constraint(equalTo: header.bottomAnchor),

            refreshBtn.topAnchor.constraint(equalTo: header.topAnchor),
            refreshBtn.trailingAnchor.constraint(equalTo: header.trailingAnchor),

            alertToggle.centerYAnchor.constraint(equalTo: badge.centerYAnchor),
            alertToggle.trailingAnchor.constraint(equalTo: header.trailingAnchor),

            sep.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 10),
            sep.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            sep.trailingAnchor.constraint(equalTo: content.trailingAnchor),

            scroll.topAnchor.constraint(equalTo: sep.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: content.bottomAnchor),

            doc.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
            stack.topAnchor.constraint(equalTo: doc.topAnchor),
            stack.leadingAnchor.constraint(equalTo: doc.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: doc.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: doc.bottomAnchor)
        ])

        self.window = win
    }

    func update(snapshot: AIMonitorSnapshot) {
        guard let win = window, win.isVisible, let stack = rootStack else { return }

        alertsCheckbox?.state = monitor.alertsEnabled ? .on : .off
        if snapshot.antigravity.isRefreshingQuota {
            refreshButton?.title = "刷新中…"
            refreshButton?.isEnabled = false
        } else {
            refreshButton?.title = "刷新"
            refreshButton?.isEnabled = true
        }

        if !snapshot.hasAnyInstalled {
            headerBadgeLabel?.stringValue = "未检测到已安装的 AI 助手"
            headerBadgeLabel?.textColor = .secondaryLabelColor
        } else if snapshot.totalRunningCount > 0 {
            headerBadgeLabel?.stringValue = "● \(snapshot.totalRunningCount) 个会话运行中"
            headerBadgeLabel?.textColor = .systemGreen
        } else {
            headerBadgeLabel?.stringValue = "全部空闲"
            headerBadgeLabel?.textColor = .secondaryLabelColor
        }

        let scrollView = stack.enclosingScrollView
        let savedOrigin = scrollView?.contentView.bounds.origin

        for v in stack.arrangedSubviews {
            stack.removeArrangedSubview(v)
            v.removeFromSuperview()
        }

        let cardWidth: CGFloat = 436
        if !snapshot.hasAnyInstalled {
            let emptyLbl = NSTextField(wrappingLabelWithString: "暂未检测到 Codex、Antigravity 或 Trae。")
            emptyLbl.font = NSFont.systemFont(ofSize: 12)
            emptyLbl.textColor = .secondaryLabelColor
            emptyLbl.preferredMaxLayoutWidth = cardWidth
            stack.addArrangedSubview(emptyLbl)
        } else {
            if snapshot.codex.isInstalled {
                stack.addArrangedSubview(makeCodexCard(snapshot.codex, width: cardWidth))
            }
            if snapshot.antigravity.isInstalled {
                stack.addArrangedSubview(makeAntigravityCard(snapshot.antigravity, width: cardWidth))
            }
            if snapshot.trae.isInstalled {
                stack.addArrangedSubview(makeTraeCard(snapshot.trae, width: cardWidth))
            }
        }

        if let sv = scrollView, let origin = savedOrigin {
            sv.documentView?.layoutSubtreeIfNeeded()
            let maxY = max(0, (sv.documentView?.frame.height ?? 0) - sv.contentView.bounds.height)
            let clampedY = min(max(0, origin.y), maxY)
            sv.contentView.scroll(to: NSPoint(x: origin.x, y: clampedY))
            sv.reflectScrolledClipView(sv.contentView)
        }
    }

    private func makeCardContainer(width: CGFloat) -> (NSBox, NSStackView) {
        let box = NSBox()
        box.boxType = .custom
        box.cornerRadius = 12
        box.borderWidth = 1
        box.borderColor = NSColor.separatorColor.withAlphaComponent(0.55)
        box.fillColor = NSColor.controlBackgroundColor
        box.contentViewMargins = NSSize(width: 14, height: 12)
        box.translatesAutoresizingMaskIntoConstraints = false
        box.widthAnchor.constraint(equalToConstant: width).isActive = true

        let inner = NSStackView()
        inner.orientation = .vertical
        inner.alignment = .leading
        inner.spacing = 8
        inner.translatesAutoresizingMaskIntoConstraints = false
        box.contentView?.addSubview(inner)
        if let cv = box.contentView {
            NSLayoutConstraint.activate([
                inner.topAnchor.constraint(equalTo: cv.topAnchor),
                inner.leadingAnchor.constraint(equalTo: cv.leadingAnchor),
                inner.trailingAnchor.constraint(equalTo: cv.trailingAnchor),
                inner.bottomAnchor.constraint(equalTo: cv.bottomAnchor)
            ])
        }
        return (box, inner)
    }

    private func makeHeaderRow(title: String, statusText: String, statusColor: NSColor, width: CGFloat) -> NSView {
        let row = NSStackView()
        row.orientation = .horizontal
        row.alignment = .centerY
        row.distribution = .fill
        row.translatesAutoresizingMaskIntoConstraints = false
        row.widthAnchor.constraint(equalToConstant: width).isActive = true

        let lbl = NSTextField(labelWithString: title)
        lbl.font = NSFont.systemFont(ofSize: 14, weight: .bold)

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let pill = NSTextField(labelWithString: statusText)
        pill.font = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        pill.textColor = statusColor

        row.addArrangedSubview(lbl)
        row.addArrangedSubview(spacer)
        row.addArrangedSubview(pill)
        return row
    }

    private func makeQuotaBlock(buckets: [AIQuotaBucket], width: CGFloat, recordedAt: Date? = nil) -> NSView {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 7
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.widthAnchor.constraint(equalToConstant: width).isActive = true

        var lastGroup = ""
        for b in buckets {
            if b.groupName != lastGroup {
                lastGroup = b.groupName
                let age = recordedAt.map { " · \(AIAgentMonitor.formatRelativeAgo($0))记录" } ?? ""
                let gl = NSTextField(labelWithString: b.groupName + age)
                gl.font = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
                gl.textColor = .secondaryLabelColor
                stack.addArrangedSubview(gl)
            }

            let rowTop = NSStackView()
            rowTop.orientation = .horizontal
            rowTop.alignment = .centerY
            rowTop.translatesAutoresizingMaskIntoConstraints = false
            rowTop.widthAnchor.constraint(equalToConstant: width).isActive = true

            let pctStr = String(format: "%.0f%%", b.remainingPercent.rounded())
            let leftText = b.isWindowExpired ? "\(b.label) · 窗口已刷新" : "\(b.label) · 剩余 \(pctStr)"
            let leftLbl = NSTextField(labelWithString: leftText)
            leftLbl.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)

            let spacer = NSView()
            spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

            let rightText = b.isUnusedWindow ? "尚未使用" : AIAgentMonitor.formatCountdown(to: b.resetAt)
            let rightLbl = NSTextField(labelWithString: rightText)
            rightLbl.font = NSFont.systemFont(ofSize: 11)
            rightLbl.textColor = .secondaryLabelColor

            rowTop.addArrangedSubview(leftLbl)
            rowTop.addArrangedSubview(spacer)
            rowTop.addArrangedSubview(rightLbl)
            stack.addArrangedSubview(rowTop)

            let bar = AIQuotaProgressBar(percent: b.remainingPercent, isUnused: b.isUnusedWindow, isExpired: b.isWindowExpired)
            bar.widthAnchor.constraint(equalToConstant: width).isActive = true
            stack.addArrangedSubview(bar)
        }
        return stack
    }

    private func makeDailyTokensBlock(_ usage: AIDailyTokenUsage, width: CGFloat) -> NSView? {
        guard usage.hasUsage else { return nil }
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.widthAnchor.constraint(equalToConstant: width).isActive = true

        let header = NSTextField(labelWithString: "今日 Token  \(AIAgentMonitor.formatTokenCount(usage.totalTokens))（\(usage.turns) 轮）")
        header.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        header.textColor = .labelColor
        stack.addArrangedSubview(header)

        let detail = NSTextField(wrappingLabelWithString: "入 \(AIAgentMonitor.formatTokenCount(usage.inputTokens)) · 缓 \(AIAgentMonitor.formatTokenCount(usage.cacheReadTokens)) · 出 \(AIAgentMonitor.formatTokenCount(usage.outputTokens))")
        detail.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        detail.textColor = .secondaryLabelColor
        detail.preferredMaxLayoutWidth = width
        stack.addArrangedSubview(detail)
        return stack
    }

    private func makeSessionsBlock(running: [AIRunningSession], lastCompleted: AIRecentCompleted?, width: CGFloat) -> NSView? {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.widthAnchor.constraint(equalToConstant: width).isActive = true

        if running.isEmpty {
            guard let lc = lastCompleted else {
                return nil
            }
            let lbl = NSTextField(wrappingLabelWithString: "最近完成：\(lc.title) · \(AIAgentMonitor.formatRelativeAgo(lc.completedAt))")
            lbl.font = NSFont.systemFont(ofSize: 11.5)
            lbl.textColor = .secondaryLabelColor
            lbl.preferredMaxLayoutWidth = width
            stack.addArrangedSubview(lbl)
        } else {
            for s in running.prefix(4) {
                var detailParts: [String] = [s.phase]
                if !s.workspace.isEmpty { detailParts.append(s.workspace) }
                detailParts.append(AIAgentMonitor.formatElapsed(since: s.startedAt))
                let line = "● \(s.title)\n   \(detailParts.joined(separator: " · "))"
                let lbl = NSTextField(wrappingLabelWithString: line)
                lbl.font = NSFont.systemFont(ofSize: 11.5)
                lbl.textColor = .labelColor
                lbl.preferredMaxLayoutWidth = width
                stack.addArrangedSubview(lbl)
            }
        }
        return stack
    }

    private func makeCodexCard(_ c: CodexSnapshot, width: CGFloat) -> NSView {
        let innerW = width - 28
        let (box, inner) = makeCardContainer(width: width)

        let statusText: String
        let statusColor: NSColor
        if !c.runningSessions.isEmpty {
            statusText = "运行中 (\(c.runningSessions.count))"
            statusColor = .systemGreen
        } else {
            statusText = "空闲"
            statusColor = .secondaryLabelColor
        }
        inner.addArrangedSubview(makeHeaderRow(title: "Codex", statusText: statusText, statusColor: statusColor, width: innerW))

        if !c.buckets.isEmpty {
            inner.addArrangedSubview(makeQuotaBlock(buckets: c.buckets, width: innerW, recordedAt: c.quotaRecordedAt))
        }
        if let cred = c.creditsText, !cred.isEmpty {
            let credLbl = NSTextField(labelWithString: cred)
            credLbl.font = NSFont.systemFont(ofSize: 11)
            credLbl.textColor = .secondaryLabelColor
            inner.addArrangedSubview(credLbl)
        }
        if let tokView = makeDailyTokensBlock(c.dailyTokens, width: innerW) {
            inner.addArrangedSubview(tokView)
        }
        if let sessView = makeSessionsBlock(running: c.runningSessions, lastCompleted: c.lastCompleted, width: innerW) {
            inner.addArrangedSubview(sessView)
        }
        return box
    }

    private func makeAntigravityCard(_ a: AntigravitySnapshot, width: CGFloat) -> NSView {
        let innerW = width - 28
        let (box, inner) = makeCardContainer(width: width)

        let statusText: String
        let statusColor: NSColor
        if !a.runningSessions.isEmpty {
            statusText = "运行中 (\(a.runningSessions.count))"
            statusColor = .systemGreen
        } else {
            statusText = "空闲"
            statusColor = .secondaryLabelColor
        }
        inner.addArrangedSubview(makeHeaderRow(title: "Antigravity", statusText: statusText, statusColor: statusColor, width: innerW))

        if case .ready = a.cliStatus {
            // Ready: hide dependency row
        } else {
            let cliRow = NSStackView()
            cliRow.orientation = .horizontal
            cliRow.alignment = .centerY
            cliRow.spacing = 6
            cliRow.translatesAutoresizingMaskIntoConstraints = false
            cliRow.widthAnchor.constraint(equalToConstant: innerW).isActive = true

            let cliLbl = NSTextField(wrappingLabelWithString: "")
            cliLbl.font = NSFont.systemFont(ofSize: 11.5)
            cliLbl.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

            switch a.cliStatus {
            case .ready:
                break
            case .notInstalled:
                cliLbl.stringValue = "agy CLI 未安装"
                cliLbl.textColor = .systemOrange
                cliRow.addArrangedSubview(cliLbl)
                let copyBtn = NSButton(title: "复制安装命令", target: self, action: #selector(onCopyAgyInstall))
                copyBtn.bezelStyle = .rounded
                copyBtn.controlSize = .small
                cliRow.addArrangedSubview(copyBtn)
            case .notLoggedIn:
                cliLbl.stringValue = "agy CLI 未登录"
                cliLbl.textColor = .systemOrange
                cliRow.addArrangedSubview(cliLbl)
                let loginBtn = NSButton(title: "复制 agy", target: self, action: #selector(onCopyAgyLogin))
                loginBtn.bezelStyle = .rounded
                loginBtn.controlSize = .small
                cliRow.addArrangedSubview(loginBtn)
            case .error(_, let msg):
                cliLbl.stringValue = "agy CLI：\(msg)"
                cliLbl.textColor = .systemOrange
                cliRow.addArrangedSubview(cliLbl)
            }
            inner.addArrangedSubview(cliRow)
        }

        let hookRow = NSStackView()
        hookRow.orientation = .horizontal
        hookRow.alignment = .centerY
        hookRow.spacing = 6
        hookRow.translatesAutoresizingMaskIntoConstraints = false
        hookRow.widthAnchor.constraint(equalToConstant: innerW).isActive = true

        let hookLbl = NSTextField(wrappingLabelWithString: "")
        hookLbl.font = NSFont.systemFont(ofSize: 11.5)
        hookLbl.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        switch a.hookStatus {
        case .installed:
            hookLbl.stringValue = "实时 Hook：已接入"
            hookLbl.textColor = .secondaryLabelColor
            hookRow.addArrangedSubview(hookLbl)
            let unBtn = NSButton(title: "卸载", target: self, action: #selector(onUninstallAgyHook))
            unBtn.bezelStyle = .rounded
            unBtn.controlSize = .small
            hookRow.addArrangedSubview(unBtn)
        case .notInstalled:
            hookLbl.stringValue = "实时 Hook：未接入"
            hookLbl.textColor = .systemOrange
            hookRow.addArrangedSubview(hookLbl)
            let inBtn = NSButton(title: "一键接入", target: self, action: #selector(onInstallAgyHook))
            inBtn.bezelStyle = .rounded
            inBtn.controlSize = .small
            hookRow.addArrangedSubview(inBtn)
        case .invalidHooksJson(let err):
            hookLbl.stringValue = "实时 Hook：\(err)"
            hookLbl.textColor = .systemRed
            hookRow.addArrangedSubview(hookLbl)
        }
        inner.addArrangedSubview(hookRow)

        if !a.buckets.isEmpty {
            inner.addArrangedSubview(makeQuotaBlock(buckets: a.buckets, width: innerW))
        } else if a.isRefreshingQuota {
            let loading = NSTextField(labelWithString: "正在查询额度…")
            loading.font = NSFont.systemFont(ofSize: 11.5)
            loading.textColor = .secondaryLabelColor
            inner.addArrangedSubview(loading)
        } else if let err = a.quotaError {
            let errLbl = NSTextField(wrappingLabelWithString: "额度暂不可用：\(err)")
            errLbl.font = NSFont.systemFont(ofSize: 11.5)
            errLbl.textColor = .systemOrange
            errLbl.preferredMaxLayoutWidth = innerW
            inner.addArrangedSubview(errLbl)
        }

        if let tokView = makeDailyTokensBlock(a.dailyTokens, width: innerW) {
            inner.addArrangedSubview(tokView)
        }
        if let sessView = makeSessionsBlock(running: a.runningSessions, lastCompleted: a.lastCompleted, width: innerW) {
            inner.addArrangedSubview(sessView)
        }
        return box
    }

    private func makeTraeCard(_ t: TraeSnapshot, width: CGFloat) -> NSView {
        let (box, inner) = makeCardContainer(width: width)
        let innerW = width - 28

        let statusText: String
        let statusColor: NSColor
        if !t.runningSessions.isEmpty {
            statusText = "运行中 (\(t.runningSessions.count))"
            statusColor = .systemGreen
        } else {
            statusText = "空闲"
            statusColor = .secondaryLabelColor
        }
        inner.addArrangedSubview(makeHeaderRow(title: "Trae", statusText: statusText, statusColor: statusColor, width: innerW))

        let hookRow = NSStackView()
        hookRow.orientation = .horizontal
        hookRow.alignment = .centerY
        hookRow.spacing = 6
        let hookLbl = NSTextField(labelWithString: "")
        hookLbl.font = NSFont.systemFont(ofSize: 11.5)
        switch t.hookStatus {
        case .installed:
            hookLbl.stringValue = "实时 Hook：已接入"
            hookLbl.textColor = .secondaryLabelColor
            hookRow.addArrangedSubview(hookLbl)
            let unBtn = NSButton(title: "卸载", target: self, action: #selector(onUninstallTraeHook))
            unBtn.bezelStyle = .rounded
            unBtn.controlSize = .small
            hookRow.addArrangedSubview(unBtn)
        case .notInstalled:
            hookLbl.stringValue = "实时 Hook：未接入"
            hookLbl.textColor = .systemOrange
            hookRow.addArrangedSubview(hookLbl)
            let inBtn = NSButton(title: "一键接入", target: self, action: #selector(onInstallTraeHook))
            inBtn.bezelStyle = .rounded
            inBtn.controlSize = .small
            hookRow.addArrangedSubview(inBtn)
        case .invalidHooksJson(let err):
            hookLbl.stringValue = "实时 Hook：\(err)"
            hookLbl.textColor = .systemRed
            hookRow.addArrangedSubview(hookLbl)
        }
        inner.addArrangedSubview(hookRow)

        if let sessView = makeSessionsBlock(running: t.runningSessions, lastCompleted: t.lastCompleted, width: innerW) {
            inner.addArrangedSubview(sessView)
        }
        return box
    }

    // MARK: - Actions

    @objc private func onRefreshClicked() {
        monitor.refreshNow(includeQuota: true)
    }

    @objc private func onToggleAlertsClicked() {
        monitor.alertsEnabled = (alertsCheckbox?.state == .on)
        onToast(monitor.alertsEnabled ? "已开启 AI 完工与低额度提醒 🔔" : "已关闭 AI 桌宠提醒")
    }

    @objc private func onInstallAgyHook() {
        let res = monitor.installAntigravityHook()
        onToast(res.ok ? "Antigravity 实时会话已接入 ✅" : "接入失败：\(res.message)")
        monitor.refreshNow(includeQuota: false)
    }

    @objc private func onUninstallAgyHook() {
        let res = monitor.uninstallAntigravityHook()
        onToast(res.ok ? "已卸载 Antigravity 实时 Hook" : "卸载失败：\(res.message)")
        monitor.refreshNow(includeQuota: false)
    }

    @objc private func onInstallTraeHook() {
        let res = monitor.installTraeHook()
        onToast(res.ok ? "Trae 实时会话已接入 ✅" : "接入失败：\(res.message)")
        monitor.refreshNow(includeQuota: false)
    }

    @objc private func onUninstallTraeHook() {
        let res = monitor.uninstallTraeHook()
        onToast(res.ok ? "已卸载 Trae 实时 Hook" : "卸载失败：\(res.message)")
        monitor.refreshNow(includeQuota: false)
    }

    @objc private func onCopyAgyInstall() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(AIAgentMonitor.agyInstallCommand, forType: .string)
        onToast("已复制 agy CLI 安装命令，粘贴到终端运行即可 📋")
    }

    @objc private func onCopyAgyLogin() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("agy", forType: .string)
        onToast("已复制 agy 命令，打开终端运行完成登录后点刷新 📋")
    }

    @objc private func onOpenCodexSite() {
        if let url = URL(string: "https://openai.com/codex") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func onOpenAgySite() {
        if let url = URL(string: "https://antigravity.google") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func onOpenTraeSite() {
        if let url = URL(string: "https://www.trae.ai") {
            NSWorkspace.shared.open(url)
        }
    }
}

if CommandLine.arguments.contains("--agy-hook") {
    AIAgentMonitor.handleAntigravityHookCLI()
    exit(0)
}
if CommandLine.arguments.contains("--trae-hook") {
    AIAgentMonitor.handleTraeHookCLI()
    exit(0)
}
if CommandLine.arguments.contains("--ai-monitor-dump") {
    AIAgentMonitor.runDiagnosticDumpAndExit()
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
