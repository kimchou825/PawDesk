import Cocoa
import ApplicationServices
import ScreenCaptureKit

enum PetState {
    case idle
    case walk
    case basketball
    case dance
    case typing
}

class PetView: NSView {
    var currentImage: NSImage?
    var faceLeft: Bool = false
    var bobOffset: CGFloat = 0
    var tiltAngle: CGFloat = 0
    var bubbleText: String?
    var trackEyes: Bool = false
    var mouseScreenPos: NSPoint = .zero
    var isTyping: Bool = false
    var typingHand: Int = 0 // 0 = left paw down, 1 = right paw down

    override var isFlipped: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        NSColor.clear.set()
        dirtyRect.fill()

        let imgSize = min(bounds.width - 8, bounds.height - 44)
        let imgX = (bounds.width - imgSize) / 2
        let imgRect = NSRect(x: imgX, y: 6 + bobOffset, width: imgSize, height: imgSize)

        if let img = currentImage {
            NSGraphicsContext.saveGraphicsState()
            let transform = NSAffineTransform()
            let cx = imgRect.midX
            let cy = imgRect.midY
            transform.translateX(by: cx, yBy: cy)
            transform.rotate(byDegrees: tiltAngle)
            if faceLeft {
                transform.scaleX(by: -1, yBy: 1)
            }
            transform.translateX(by: -cx, yBy: -cy)
            transform.concat()

            img.draw(in: imgRect, from: .zero, operation: .sourceOver, fraction: 1.0)
            NSGraphicsContext.restoreGraphicsState()

            if trackEyes, let winOrigin = window?.frame.origin {
                drawTrackedPupils(in: imgRect, winOrigin: winOrigin)
            }

            if isTyping {
                drawKeyboardAndPaws(in: imgRect)
            }
        }

        if let text = bubbleText, !text.isEmpty {
            drawSpeechBubble(text: text)
        }
    }

    private func drawTrackedPupils(in imgRect: NSRect, winOrigin: NSPoint) {
        // Eye centers in the 256x256 overalls idle image, converted to AppKit coordinates.
        let eyes: [(nx: CGFloat, ny: CGFloat, maxRX: CGFloat, maxRY: CGFloat)] = [
            (109.0 / 256.0, 1.0 - 93.0 / 256.0, 5.0 / 256.0, 6.5 / 256.0),
            (142.0 / 256.0, 1.0 - 93.0 / 256.0, 5.0 / 256.0, 6.5 / 256.0)
        ]
        let pupilW = imgRect.width * (12.0 / 256.0)
        let pupilH = imgRect.height * (12.5 / 256.0)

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
            NSBezierPath(ovalIn: pRect).fill()
        }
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

    private func drawSpeechBubble(text: String) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: NSColor(calibratedRed: 0.12, green: 0.12, blue: 0.14, alpha: 1.0)
        ]
        let attrStr = NSAttributedString(string: text, attributes: attrs)
        let textSize = attrStr.size()
        let padX: CGFloat = 14
        let padY: CGFloat = 5
        let bubbleW = min(bounds.width - 6, textSize.width + padX * 2)
        let bubbleH = textSize.height + padY * 2
        let bubbleX = (bounds.width - bubbleW) / 2
        let bubbleY = bounds.height - bubbleH - 4

        let bubbleRect = NSRect(x: bubbleX, y: bubbleY, width: bubbleW, height: bubbleH)
        let path = NSBezierPath(roundedRect: bubbleRect, xRadius: 10, yRadius: 10)

        NSColor(calibratedWhite: 1.0, alpha: 0.94).setFill()
        path.fill()
        NSColor(calibratedRed: 0.15, green: 0.15, blue: 0.18, alpha: 0.85).setStroke()
        path.lineWidth = 1.5
        path.stroke()

        let textRect = NSRect(
            x: bubbleRect.minX + (bubbleW - textSize.width) / 2,
            y: bubbleRect.minY + (bubbleH - textSize.height) / 2,
            width: textSize.width,
            height: textSize.height
        )
        attrStr.draw(in: textRect)
    }
}

class PetWindow: NSWindow {
    override var canBecomeKey: Bool { true }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var window: PetWindow!
    var petView: PetView!
    var statusItem: NSStatusItem!

    var idleFrames: [NSImage] = []
    var idleEyesImg: NSImage?
    var typeFrames: [NSImage] = []
    var walkFrames: [NSImage] = []
    var moveUpFrames: [NSImage] = []
    var moveDownFrames: [NSImage] = []
    var basketballFrames: [NSImage] = []
    var danceFrames: [NSImage] = []

    var state: PetState = .idle
    var autoWalk: Bool = true
    var avoidText: Bool = true
    var lastTextCheckTime: Date = .distantPast
    var isCheckingText: Bool = false
    var isEscapingText: Bool = false
    var escapeTarget: NSPoint? = nil
    var direction: CGFloat = 1.0
    var tick: Double = 0
    var actionEndTime: Date?
    var typingEndTime: Date?
    var typingHand: Int = 0
    var demoTypingTimer: Timer?
    var globalKeyMonitor: Any?
    var eventTap: CFMachPort?
    var nextIdleWalkSwitch: Date = Date().addingTimeInterval(Double.random(in: 12...20))
    var bubbleEndTime: Date?

    var isDragging: Bool = false
    var dragStartMouse: NSPoint = .zero
    var dragStartOrigin: NSPoint = .zero
    var movedDuringDrag: Bool = false

    var petSize: CGFloat = 116

    let quotes = [
        "鸡你太美~",
        "练习时长两年半",
        "你干嘛~哎哟",
        "唱、跳、rap、篮球",
        "小黑子露出鸡脚了吧",
        "只因你太美 🏀",
        "全民制作人们大家好"
    ]

    func applicationDidFinishLaunching(_ notification: Notification) {
        loadAssets()
        setupWindow()
        setupStatusBar()
        setupKeyboardMonitor()
        startLoop()
        showBubble("全民制作人们大家好 🏀", duration: 3.0)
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

        // Primary: CGEventTap (most reliable for global keyDown on macOS)
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        if let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, userInfo in
                if type == .keyDown, let userInfo = userInfo {
                    let delegate = Unmanaged<AppDelegate>.fromOpaque(userInfo).takeUnretainedValue()
                    DispatchQueue.main.async {
                        delegate.onUserKeyPress()
                    }
                }
                return Unmanaged.passUnretained(event)
            },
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

    private func onUserKeyPress() {
        typingHand = 1 - typingHand
        state = .typing
        typingEndTime = Date().addingTimeInterval(0.7)
        actionEndTime = nil
    }

    private func loadAssets() {
        let execDir = (Bundle.main.bundlePath as NSString)
        let bundleRes = Bundle.main.resourcePath ?? ""
        let candidates = [
            bundleRes + "/assets",
            (execDir.deletingLastPathComponent) + "/assets",
            "/Users/bytedance/.gemini/antigravity/scratch/kunkun-pet/assets"
        ]
        var assetsDir = candidates.last!
        for c in candidates {
            if FileManager.default.fileExists(atPath: c + "/idle_0.png") {
                assetsDir = c
                break
            }
        }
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
        basketballFrames = loadSeq("bball", count: 4)
        danceFrames = loadSeq("dance", count: 4)
    }

    private func setupWindow() {
        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let winW = max(petSize, 180)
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
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.ignoresMouseEvents = false

        petView = PetView(frame: NSRect(origin: .zero, size: winRect.size))
        petView.currentImage = idleFrames.first
        window.contentView = petView
        window.makeKeyAndOrderFront(nil)

        NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp, .rightMouseDown]) { [weak self] event in
            guard let self = self, event.window == self.window else { return event }
            switch event.type {
            case .leftMouseDown:
                self.isDragging = true
                self.movedDuringDrag = false
                self.dragStartMouse = NSEvent.mouseLocation
                self.dragStartOrigin = self.window.frame.origin
            case .leftMouseDragged:
                if self.isDragging {
                    let cur = NSEvent.mouseLocation
                    let dx = cur.x - self.dragStartMouse.x
                    let dy = cur.y - self.dragStartMouse.y
                    if hypot(dx, dy) > 4 { self.movedDuringDrag = true }
                    self.window.setFrameOrigin(NSPoint(x: self.dragStartOrigin.x + dx, y: self.dragStartOrigin.y + dy))
                }
            case .leftMouseUp:
                if self.isDragging {
                    self.isDragging = false
                    if !self.movedDuringDrag {
                        self.triggerRandomAction()
                    } else if self.avoidText {
                        self.checkUnderSelfAndEscapeAsync()
                    }
                }
            case .rightMouseDown:
                self.showContextMenu(with: event)
            default:
                break
            }
            return nil
        }
    }

    private func setupStatusBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "🏀"
        statusItem.menu = buildMenu()
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(withTitle: "🏀 打篮球", action: #selector(doBasketball), keyEquivalent: "")
        menu.addItem(withTitle: "🕺 铁山靠 / 唱跳", action: #selector(doDance), keyEquivalent: "")
        menu.addItem(withTitle: "⌨️ 模拟打字演示", action: #selector(doTypingDemo), keyEquivalent: "")
        let hasPerm = (eventTap != nil)
        let permTitle = hasPerm ? "✅ 全局打字监听运行中" : "⚠️ 未获键盘权限（点此去「输入监控」重新勾选）"
        menu.addItem(withTitle: permTitle, action: #selector(openInputMonitoringSettings), keyEquivalent: "")
        let avoidTitle = avoidText ? "👀 智能避让文字：开" : "👀 智能避让文字：关"
        menu.addItem(withTitle: avoidTitle, action: #selector(toggleAvoidText), keyEquivalent: "")
        menu.addItem(withTitle: "🚶 桌面溜达", action: #selector(doWalk), keyEquivalent: "")
        menu.addItem(withTitle: "🧍 原地待机", action: #selector(doIdle), keyEquivalent: "")
        menu.addItem(NSMenuItem.separator())

        let sizeMenu = NSMenu()
        sizeMenu.addItem(withTitle: "小号 (92px)", action: #selector(setSizeSmall), keyEquivalent: "")
        sizeMenu.addItem(withTitle: "中号 (116px)", action: #selector(setSizeMedium), keyEquivalent: "")
        sizeMenu.addItem(withTitle: "大号 (160px)", action: #selector(setSizeLarge), keyEquivalent: "")
        let sizeItem = NSMenuItem(title: "📐 调整大小", action: nil, keyEquivalent: "")
        sizeItem.submenu = sizeMenu
        menu.addItem(sizeItem)

        menu.addItem(withTitle: "📍 回到屏幕底部中央", action: #selector(resetPosition), keyEquivalent: "")
        menu.addItem(NSMenuItem.separator())
        menu.addItem(withTitle: "❌ 退出坤坤桌宠", action: #selector(quitApp), keyEquivalent: "q")
        return menu
    }

    private func showContextMenu(with event: NSEvent) {
        NSMenu.popUpContextMenu(buildMenu(), with: event, for: petView)
    }

    @objc func doBasketball() {
        state = .basketball
        actionEndTime = Date().addingTimeInterval(4.0)
        showBubble("唱、跳、rap、篮球 🏀", duration: 3.0)
    }

    @objc func doDance() {
        state = .dance
        actionEndTime = Date().addingTimeInterval(4.0)
        showBubble("鸡你太美~ 🐥", duration: 3.0)
    }

    @objc func toggleAvoidText() {
        avoidText.toggle()
        if avoidText && !CGPreflightScreenCaptureAccess() {
            CGRequestScreenCaptureAccess()
        }
        showBubble(avoidText ? "已开启文字避让 👀" : "已关闭文字避让", duration: 2.0)
    }

    @objc func openInputMonitoringSettings() {
        CGRequestListenEventAccess()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc func doTypingDemo() {
        demoTypingTimer?.invalidate()
        showBubble("疯狂敲代码中 ⌨️", duration: 2.5)
        var taps = 0
        demoTypingTimer = Timer.scheduledTimer(withTimeInterval: 0.14, repeats: true) { [weak self] timer in
            self?.onUserKeyPress()
            taps += 1
            if taps >= 18 {
                timer.invalidate()
            }
        }
    }

    @objc func doWalk() {
        autoWalk = true
        state = .walk
        actionEndTime = nil
    }

    @objc func doIdle() {
        autoWalk = false
        state = .idle
        actionEndTime = nil
    }

    @objc func setSizeSmall() { resizePet(to: 92) }
    @objc func setSizeMedium() { resizePet(to: 116) }
    @objc func setSizeLarge() { resizePet(to: 160) }

    private func resizePet(to newSize: CGFloat) {
        petSize = newSize
        var frame = window.frame
        frame.size = NSSize(width: max(petSize, 180), height: petSize + 44)
        window.setFrame(frame, display: true)
        petView.frame = NSRect(origin: .zero, size: frame.size)
    }

    @objc func resetPosition() {
        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        window.setFrameOrigin(NSPoint(x: screenFrame.midX - petSize / 2, y: screenFrame.minY + 10))
    }

    @objc func quitApp() {
        NSApp.terminate(nil)
    }

    private func triggerRandomAction() {
        if Bool.random() {
            state = .basketball
        } else {
            state = .dance
        }
        actionEndTime = Date().addingTimeInterval(3.5)
        let quote = quotes.randomElement() ?? "你干嘛~哎哟"
        showBubble(quote, duration: 2.8)
    }

    private func showBubble(_ text: String, duration: TimeInterval) {
        petView.bubbleText = text
        bubbleEndTime = Date().addingTimeInterval(duration)
    }

    private func startLoop() {
        Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            self?.updateFrame()
        }
    }

    private func updateFrame() {
        tick += 1.0 / 30.0

        if let end = bubbleEndTime, Date() > end {
            petView.bubbleText = nil
            bubbleEndTime = nil
        }

        if let tEnd = typingEndTime, Date() > tEnd {
            typingEndTime = nil
            if state == .typing {
                state = .idle
                nextIdleWalkSwitch = Date().addingTimeInterval(Double.random(in: 15...25))
            }
        }

        if let end = actionEndTime, Date() > end {
            actionEndTime = nil
            state = .idle
            nextIdleWalkSwitch = Date().addingTimeInterval(Double.random(in: 15...25))
        }

        if actionEndTime == nil && typingEndTime == nil && autoWalk && !isDragging && Date() > nextIdleWalkSwitch {
            if state == .idle {
                let roll = Double.random(in: 0..<1)
                if roll < 0.45 {
                    state = .walk
                    if Bool.random() { direction *= -1 }
                    nextIdleWalkSwitch = Date().addingTimeInterval(Double.random(in: 3.0...5.0))
                } else if roll < 0.75 {
                    state = .basketball
                    actionEndTime = Date().addingTimeInterval(Double.random(in: 3.0...4.0))
                    if Double.random(in: 0..<1) < 0.5 {
                        showBubble(quotes.randomElement() ?? "唱、跳、rap、篮球", duration: 2.6)
                    }
                } else {
                    state = .dance
                    actionEndTime = Date().addingTimeInterval(Double.random(in: 3.0...4.0))
                    if Double.random(in: 0..<1) < 0.5 {
                        showBubble(quotes.randomElement() ?? "鸡你太美~", duration: 2.6)
                    }
                }
            } else if state == .walk {
                state = .idle
                nextIdleWalkSwitch = Date().addingTimeInterval(Double.random(in: 15.0...25.0))
            }
        }

        petView.mouseScreenPos = NSEvent.mouseLocation
        petView.trackEyes = false
        petView.isTyping = false

        if isDragging {
            let idx = Int(tick * 5.0) % max(1, danceFrames.count)
            petView.currentImage = danceFrames.isEmpty ? nil : danceFrames[idx]
            petView.bobOffset = 0
            petView.tiltAngle = CGFloat(sin(tick * 8.0) * 5.0)
            petView.needsDisplay = true
            return
        }

        switch state {
        case .idle:
            // Calm idle: blink briefly every ~4.5 seconds, track mouse with eyes when open
            let blinkPhase = tick.truncatingRemainder(dividingBy: 4.5)
            let isBlinking = (blinkPhase > 4.32 && idleFrames.count > 1)
            if isBlinking {
                petView.currentImage = idleFrames[1]
                petView.trackEyes = false
            } else {
                petView.currentImage = idleEyesImg ?? idleFrames.first
                petView.trackEyes = (idleEyesImg != nil)
            }
            petView.bobOffset = 0
            petView.tiltAngle = 0

            // Periodically check if screen content scrolled/changed under the pet
            if avoidText && !isCheckingText && Date().timeIntervalSince(lastTextCheckTime) > 1.5 {
                lastTextCheckTime = Date()
                checkUnderSelfAndEscapeAsync()
            }
        case .walk:
            let idx = Int(tick * 4.5) % max(1, walkFrames.count)
            petView.currentImage = walkFrames.isEmpty ? nil : walkFrames[idx]
            petView.bobOffset = CGFloat(abs(sin(tick * 4.5)) * 1.5)
            petView.tiltAngle = 0

            // If escaping text toward a 2D blank target, walk smoothly straight there
            if isEscapingText, let target = escapeTarget {
                var origin = window.frame.origin
                let dx = target.x - origin.x
                let dy = target.y - origin.y
                let dist = hypot(dx, dy)
                if dist <= 4.0 {
                    window.setFrameOrigin(target)
                    isEscapingText = false
                    escapeTarget = nil
                    state = .idle
                    petView.currentImage = idleEyesImg ?? idleFrames.first
                    petView.bobOffset = 0
                    petView.faceLeft = false
                    nextIdleWalkSwitch = Date().addingTimeInterval(Double.random(in: 15.0...25.0))
                } else {
                    let speed: CGFloat = 2.6
                    origin.x += (dx / dist) * speed
                    origin.y += (dy / dist) * speed
                    if abs(dy) > abs(dx) {
                        let frames = dy > 0 ? moveUpFrames : moveDownFrames
                        let frameIndex = Int(tick * 4.5) % max(1, frames.count)
                        petView.currentImage = frames.isEmpty ? idleFrames.first : frames[frameIndex]
                        petView.faceLeft = false
                    } else {
                        petView.faceLeft = dx < 0
                    }
                    window.setFrameOrigin(origin)
                }
                break
            }

            petView.faceLeft = direction < 0

            // Periodically check desktop pixels ahead asynchronously to avoid walking over text
            if avoidText && !isCheckingText && Date().timeIntervalSince(lastTextCheckTime) > 0.35 {
                lastTextCheckTime = Date()
                checkTextAheadAsync()
            }

            let screenFrame = (window.screen ?? NSScreen.main)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
            var origin = window.frame.origin
            origin.x += direction * 1.0
            if origin.x + window.frame.width >= screenFrame.maxX {
                origin.x = screenFrame.maxX - window.frame.width
                direction = -1.0
            } else if origin.x <= screenFrame.minX {
                origin.x = screenFrame.minX
                direction = 1.0
            }
            window.setFrameOrigin(origin)
        case .basketball:
            let idx = Int(tick * 4.5) % max(1, basketballFrames.count)
            petView.currentImage = basketballFrames.isEmpty ? nil : basketballFrames[idx]
            petView.bobOffset = CGFloat(abs(sin(tick * 4.5)) * 2.0)
            petView.tiltAngle = 0
        case .dance:
            let idx = Int(tick * 4.5) % max(1, danceFrames.count)
            petView.currentImage = danceFrames.isEmpty ? nil : danceFrames[idx]
            petView.bobOffset = CGFloat(abs(sin(tick * 4.5)) * 2.0)
            petView.tiltAngle = CGFloat(sin(tick * 4.5) * 2.5)
        case .typing:
            if !typeFrames.isEmpty {
                let idx = typingHand % typeFrames.count
                petView.currentImage = typeFrames[idx]
                petView.trackEyes = false
                petView.isTyping = false
                petView.bobOffset = (typingHand == 0 ? 1.5 : 0.0)
                petView.tiltAngle = 0
            } else {
                petView.currentImage = idleEyesImg ?? idleFrames.first
                petView.trackEyes = (idleEyesImg != nil)
                petView.isTyping = true
                petView.typingHand = typingHand
                petView.bobOffset = (typingHand == 0 ? 1.5 : 0.0)
                petView.tiltAngle = (typingHand == 0 ? -1.5 : 1.5)
            }
        }

        petView.needsDisplay = true
    }

    private func checkUnderSelfAndEscapeAsync() {
        guard CGPreflightScreenCaptureAccess(), let screen = (window.screen ?? NSScreen.main), !isCheckingText else { return }
        let sFrame = screen.frame
        let vFrame = screen.visibleFrame
        let winFrame = window.frame
        let winNum = CGWindowID(window.windowNumber)
        let curPetSize = petSize
        isCheckingText = true

        Task {
            defer {
                DispatchQueue.main.async { self.isCheckingText = false }
            }
            guard let content = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true),
                  let display = content.displays.first(where: { $0.frame.intersects(sFrame) }) ?? content.displays.first else {
                return
            }
            let excluded = content.windows.filter { $0.windowID == winNum }
            let filter = SCContentFilter(display: display, excludingWindows: excluded)

            // Capture full display once at 1/2 scale for fast 2D blank-spot search
            let mapW = max(160, Int(display.frame.width / 2))
            let mapH = max(100, Int(display.frame.height / 2))
            let cfg = SCStreamConfiguration()
            cfg.width = mapW
            cfg.height = mapH
            cfg.showsCursor = false

            guard let cgImg = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: cfg) else {
                return
            }

            var gray = [UInt8](repeating: 0, count: mapW * mapH)
            let cs = CGColorSpaceCreateDeviceGray()
            guard let ctx = CGContext(data: &gray, width: mapW, height: mapH, bitsPerComponent: 8, bytesPerRow: mapW, space: cs, bitmapInfo: CGImageAlphaInfo.none.rawValue) else {
                return
            }
            ctx.draw(cgImg, in: CGRect(x: 0, y: 0, width: mapW, height: mapH))

            let scaleX = CGFloat(mapW) / display.frame.width
            let scaleY = CGFloat(mapH) / display.frame.height

            func densityAt(appKitOrigin: NSPoint) -> Double {
                let bodyCenterX = appKitOrigin.x + winFrame.width / 2 - sFrame.minX
                let bodyCenterY_cg = sFrame.height - (appKitOrigin.y + 12 + curPetSize / 2 - sFrame.minY)
                let boxW = Int(curPetSize * 0.8 * scaleX)
                let boxH = Int(curPetSize * 0.8 * scaleY)
                let x1 = max(0, min(mapW - 2, Int(bodyCenterX * scaleX) - boxW / 2))
                let y1 = max(0, min(mapH - 2, Int(bodyCenterY_cg * scaleY) - boxH / 2))
                let x2 = max(x1 + 1, min(mapW - 1, x1 + boxW))
                let y2 = max(y1 + 1, min(mapH - 1, y1 + boxH))
                var edges = 0
                let total = (x2 - x1) * (y2 - y1)
                for y in y1..<y2 {
                    let row = y * mapW
                    let nextRow = (y + 1) * mapW
                    for x in x1..<x2 {
                        let c = Int(gray[row + x])
                        if abs(c - Int(gray[row + x + 1])) > 14 || abs(c - Int(gray[nextRow + x])) > 14 {
                            edges += 1
                        }
                    }
                }
                return Double(edges) / Double(max(1, total))
            }

            let curDense = densityAt(appKitOrigin: winFrame.origin)
            guard curDense > 0.010 else { return }

            // Search 2D grid around current position for the nearest blank area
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
                    if dist >= 40 && dist <= 700 {
                        let d = densityAt(appKitOrigin: cand)
                        // Strongly prefer truly blank spots (d < 0.005), then shortest distance
                        let score = (d <= 0.005 ? 0.0 : d * 20000.0) + Double(dist)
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
                    self.state = .walk
                    self.actionEndTime = nil
                    self.nextIdleWalkSwitch = Date().addingTimeInterval(15.0)
                    if Double.random(in: 0..<1) < 0.35 {
                        let escapeQuotes = ["你干嘛~哎哟", "小黑子别推我", "只因你太美 🏀", "练习时长两年半", "鸡你太美~"]
                        self.showBubble(escapeQuotes.randomElement() ?? "你干嘛~哎哟", duration: 2.0)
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
        guard CGPreflightScreenCaptureAccess(), let screen = NSScreen.main else { return }
        let screenH = screen.frame.height
        let winFrame = window.frame
        let winNum = CGWindowID(window.windowNumber)
        let curDir = direction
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

            let sampleW: CGFloat = 48
            let sampleH: CGFloat = 64
            let sampleY_cg = screenH - (winFrame.minY + 12) - sampleH

            let aheadX = curDir > 0 ? (winFrame.midX + curPetSize * 0.35) : (winFrame.midX - curPetSize * 0.35 - sampleW)
            let behindX = curDir > 0 ? (winFrame.midX - curPetSize * 0.35 - sampleW) : (winFrame.midX + curPetSize * 0.35)

            let aheadDense = await self.measureEdgeDensity(filter: filter, rect: CGRect(x: aheadX, y: sampleY_cg, width: sampleW, height: sampleH), displayFrame: display.frame)
            if aheadDense > 0.04 {
                let behindDense = await self.measureEdgeDensity(filter: filter, rect: CGRect(x: behindX, y: sampleY_cg, width: sampleW, height: sampleH), displayFrame: display.frame)
                DispatchQueue.main.async {
                    guard self.state == .walk else { return }
                    if behindDense <= 0.04 {
                        self.direction *= -1
                        self.petView.faceLeft = self.direction < 0
                    } else {
                        self.state = .idle
                        self.nextIdleWalkSwitch = Date().addingTimeInterval(Double.random(in: 12.0...20.0))
                    }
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
