import AppKit

/// Full-screen selection overlay (macOS-native style):
///  • Move the mouse over a window → it highlights; click to capture that whole window (auto-sized).
///  • Or drag a rectangle → capture that exact region.
///  • Esc or right-click cancels.
/// Returns the chosen rect in AppKit screen coordinates (origin = bottom-left of primary display).
final class RegionCaptureWindowController: NSWindowController {

    /// What the user picked. `windowID` is non-nil when they clicked a window (vs. dragged a region).
    struct Selection {
        let rect: CGRect            // AppKit screen coords
        let windowID: CGWindowID?
    }

    private static var current: RegionCaptureWindowController?

    private var completionHandler: ((Selection?) -> Void)?
    private var localMonitor: Any?
    private var globalMonitor: Any?
    private var safetyTimer: DispatchSourceTimer?

    static func show(hint: String = "Click a window to capture it, or drag to select a region",
                     completion: @escaping (Selection?) -> Void) {
        current?.forceClose()
        let c = RegionCaptureWindowController(hint: hint, completion: completion)
        current = c
        c.showWindow(nil)
    }

    private init(hint: String, completion: @escaping (Selection?) -> Void) {
        self.completionHandler = completion

        let screenFrame = NSScreen.screens.reduce(CGRect.zero) { $0.union($1.frame) }
        let win = NSWindow(contentRect: screenFrame, styleMask: [.borderless],
                           backing: .buffered, defer: false)
        win.level = NSWindow.Level(rawValue: 10)   // below menu bar(24)/Dock(20): never locks the user out
        win.backgroundColor = .clear
        win.isOpaque = false
        win.ignoresMouseEvents = false
        win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        win.acceptsMouseMovedEvents = true

        super.init(window: win)

        let view = SelectionView(frame: CGRect(origin: .zero, size: screenFrame.size))
        view.hint = hint
        view.ownWindowNumber = win.windowNumber
        view.onComplete = { [weak self] sel in self?.dismiss(with: sel) }
        win.contentView = view

        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            if e.keyCode == 53 { self?.dismiss(with: nil); return nil }
            return e
        }
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] e in
            if e.keyCode == 53 { self?.dismiss(with: nil) }
        }
        let t = DispatchSource.makeTimerSource(queue: .main)
        t.schedule(deadline: .now() + 60)
        t.setEventHandler { [weak self] in self?.dismiss(with: nil) }
        t.resume()
        safetyTimer = t
    }

    required init?(coder: NSCoder) { fatalError() }

    override func showWindow(_ sender: Any?) {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        NSCursor.crosshair.push()
    }

    func dismiss(with selection: Selection?) {
        teardown()
        let h = completionHandler; completionHandler = nil
        h?(selection)
        RegionCaptureWindowController.current = nil
    }

    private func forceClose() {
        teardown()
        completionHandler = nil
        RegionCaptureWindowController.current = nil
    }

    private func teardown() {
        safetyTimer?.cancel(); safetyTimer = nil
        NSCursor.pop()
        window?.orderOut(nil)
        if let m = localMonitor  { NSEvent.removeMonitor(m); localMonitor = nil }
        if let m = globalMonitor { NSEvent.removeMonitor(m); globalMonitor = nil }
    }
}

// MARK: - Selection view

private final class SelectionView: NSView {

    var onComplete: ((RegionCaptureWindowController.Selection?) -> Void)?
    var hint: String = ""
    var ownWindowNumber: Int = 0

    private var startPoint: NSPoint = .zero
    private var currentRect: NSRect = .zero
    private var isDragging = false
    private var hoveredWindowRect: NSRect?    // in view coords
    private var hoveredWindowID: CGWindowID?
    private var trackingArea: NSTrackingArea?

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.makeFirstResponder(self)
        updateTrackingAreas()
        updateHoveredWindow()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = trackingArea { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: bounds,
                               options: [.activeAlways, .mouseMoved, .inVisibleRect],
                               owner: self, userInfo: nil)
        addTrackingArea(t); trackingArea = t
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.3).setFill()
        dirtyRect.fill()

        // Region drag in progress
        if isDragging, !currentRect.isEmpty {
            drawSelection(currentRect)
            return
        }
        // Otherwise highlight the window under the cursor
        if let r = hoveredWindowRect {
            drawSelection(r, label: String(format: "%.0f × %.0f", r.width, r.height))
        }
    }

    private func drawSelection(_ rect: NSRect, label customLabel: String? = nil) {
        NSGraphicsContext.current?.cgContext.clear(rect)
        NSColor.systemBlue.withAlphaComponent(0.12).setFill()
        rect.fill()
        NSColor.systemBlue.setStroke()
        let path = NSBezierPath(rect: rect.insetBy(dx: 0.75, dy: 0.75))
        path.lineWidth = 2
        path.stroke()

        let label = customLabel ?? String(format: "%.0f × %.0f", rect.width, rect.height)
        let attrs: [NSAttributedString.Key: Any] = [
            .foregroundColor: NSColor.white,
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium),
            .backgroundColor: NSColor.black.withAlphaComponent(0.65),
        ]
        let ns = label as NSString
        let sz = ns.size(withAttributes: attrs)
        var pt = NSPoint(x: rect.minX, y: rect.maxY + 4)
        pt.x = min(max(pt.x, bounds.minX + 4), bounds.maxX - sz.width - 4)
        pt.y = min(pt.y, bounds.maxY - sz.height - 4)
        ns.draw(at: pt, withAttributes: attrs)
    }

    // MARK: Mouse

    override func mouseMoved(with event: NSEvent) {
        guard !isDragging else { return }
        updateHoveredWindow()
    }

    override func mouseDown(with event: NSEvent) {
        startPoint = convert(event.locationInWindow, from: nil)
        currentRect = NSRect(origin: startPoint, size: .zero)
        isDragging = false   // becomes true only once the mouse actually moves
    }

    override func mouseDragged(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        let dx = abs(pt.x - startPoint.x), dy = abs(pt.y - startPoint.y)
        if dx > 3 || dy > 3 { isDragging = true }
        currentRect = NSRect(x: min(startPoint.x, pt.x), y: min(startPoint.y, pt.y),
                             width: dx, height: dy)
        setNeedsDisplay(bounds)
    }

    override func mouseUp(with event: NSEvent) {
        let result: RegionCaptureWindowController.Selection?
        if isDragging, currentRect.width > 4, currentRect.height > 4 {
            // Region drag → that rectangle (no window identity)
            if let screen = window?.convertToScreen(convert(currentRect, to: nil)) {
                result = .init(rect: screen, windowID: nil)
            } else { result = nil }
        } else if let r = hoveredWindowRect {
            // Click without drag → the highlighted window
            if let screen = window?.convertToScreen(convert(r, to: nil)) {
                result = .init(rect: screen, windowID: hoveredWindowID)
            } else { result = nil }
        } else {
            result = nil
        }
        isDragging = false
        onComplete?(result)
    }

    override func rightMouseDown(with event: NSEvent) { onComplete?(nil) }

    // MARK: Window-under-cursor detection

    private func updateHoveredWindow() {
        let (newRect, newID) = windowUnderCursor()
        if newRect != hoveredWindowRect {
            hoveredWindowRect = newRect
            hoveredWindowID = newID
            setNeedsDisplay(bounds)
        }
    }

    /// Find the topmost real window under the mouse; return its rect (view coords) + windowID.
    private func windowUnderCursor() -> (NSRect?, CGWindowID?) {
        let mouse = NSEvent.mouseLocation   // AppKit global (bottom-left origin of primary)
        let primaryHeight = NSScreen.screens.first?.frame.height ?? NSScreen.main?.frame.height ?? 0
        let cgPoint = CGPoint(x: mouse.x, y: primaryHeight - mouse.y)   // CG global (top-left)

        guard let list = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID
        ) as? [[CFString: Any]] else { return (nil, nil) }

        for info in list {   // front-to-back z-order
            guard
                let layer = info[kCGWindowLayer] as? Int, layer == 0,
                let wid = info[kCGWindowNumber] as? Int, wid != ownWindowNumber,
                let d = info[kCGWindowBounds] as? [String: CGFloat],
                let cgBounds = CGRect(dictionaryRepresentation: d as CFDictionary),
                cgBounds.width > 40, cgBounds.height > 40,
                cgBounds.contains(cgPoint)
            else { continue }

            // CG (top-left) → AppKit global (bottom-left)
            let screenRect = CGRect(x: cgBounds.minX, y: primaryHeight - cgBounds.maxY,
                                    width: cgBounds.width, height: cgBounds.height)
            guard let win = window else { return (nil, nil) }
            let inWindow = win.convertFromScreen(screenRect)
            return (convert(inWindow, from: nil), CGWindowID(wid))
        }
        return (nil, nil)
    }
}
