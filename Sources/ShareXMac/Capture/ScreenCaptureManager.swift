import AppKit
import CoreGraphics
import ScreenCaptureKit

/// Wraps CoreGraphics / ScreenCaptureKit screen capture.
final class ScreenCaptureManager {

    // MARK: - Permission

    static func requestPermission() {
        // Triggers the permission dialog without crashing.
        CGRequestScreenCaptureAccess()
    }

    static var hasPermission: Bool {
        CGPreflightScreenCaptureAccess()
    }

    // MARK: - Full screen

    func captureFullScreen() async -> NSImage? {
        if #available(macOS 14.0, *) {
            if let img = await captureFullScreenSCK() { return img }
        }
        return captureFullScreenCG()
    }

    private func captureFullScreenCG() -> NSImage? {
        guard let cg = CGDisplayCreateImage(CGMainDisplayID()) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }

    @available(macOS 14.0, *)
    private func captureFullScreenSCK() async -> NSImage? {
        do {
            let content = try await SCShareableContent.current
            guard let display = content.displays.first else { return nil }
            let config = SCStreamConfiguration()
            config.width  = display.width
            config.height = display.height
            config.scalesToFit = false
            config.showsCursor = AppSettings.shared.captureCursor
            let filter = SCContentFilter(display: display, excludingWindows: [])
            let cg = try await SCScreenshotManager.captureImage(contentFilter: filter,
                                                                 configuration: config)
            return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        } catch {
            return nil
        }
    }

    // MARK: - Active window

    func captureActiveWindow() async -> NSImage? {
        guard let info = frontmostWindowInfo() else { return await captureFullScreen() }

        // Try window-specific capture first
        if let cg = CGWindowListCreateImage(.null, .optionIncludingWindow,
                                            CGWindowID(info.windowID),
                                            [.boundsIgnoreFraming, .bestResolution]) {
            return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        }
        // Fallback: crop from full display
        return await captureRegion(info.bounds)
    }

    // MARK: - Region

    /// `rect` is in AppKit screen coordinates (origin = bottom-left of primary display).
    func captureRegion(_ rect: CGRect) async -> NSImage? {
        guard rect.width > 1, rect.height > 1 else { return nil }

        // Find which screen this rect lives on (handles multi-display)
        let screen = NSScreen.screens.first { $0.frame.intersects(rect) }
            ?? NSScreen.main
        guard let screen else { return nil }

        let screenFrame = screen.frame          // AppKit coords (Y up)
        let displayID   = screen.displayID

        // Convert AppKit → CoreGraphics coordinates (Y flipped within the screen)
        let cgY = screenFrame.maxY - rect.maxY  // distance from top of screen
        let cgRect = CGRect(x: rect.minX - screenFrame.minX,
                            y: cgY,
                            width: rect.width,
                            height: rect.height)

        if let cg = CGDisplayCreateImage(displayID, rect: cgRect) {
            return NSImage(cgImage: cg, size: rect.size)
        }

        // Last-resort: crop from full display image
        guard let full = CGDisplayCreateImage(displayID) else { return nil }
        let scaleX = CGFloat(full.width)  / screenFrame.width
        let scaleY = CGFloat(full.height) / screenFrame.height
        let scaledRect = CGRect(x: cgRect.minX * scaleX, y: cgRect.minY * scaleY,
                                width: cgRect.width * scaleX, height: cgRect.height * scaleY)
        guard let cropped = full.cropping(to: scaledRect) else { return nil }
        return NSImage(cgImage: cropped, size: rect.size)
    }

    // MARK: - Specific window by ID

    func captureWindowID(_ windowID: CGWindowID) async -> NSImage? {
        if let cg = CGWindowListCreateImage(.null, .optionIncludingWindow, windowID,
                                            [.boundsIgnoreFraming, .bestResolution]) {
            return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        }
        // Fallback: get bounds and crop
        guard let list = CGWindowListCopyWindowInfo([.optionIncludingWindow], windowID)
                            as? [[CFString: Any]],
              let info = list.first,
              let d = info[kCGWindowBounds] as? [String: CGFloat],
              let bounds = CGRect(dictionaryRepresentation: d as CFDictionary) else { return nil }
        let primaryH = NSScreen.screens.first?.frame.height ?? 0
        let appkit = CGRect(x: bounds.minX, y: primaryH - bounds.maxY,
                            width: bounds.width, height: bounds.height)
        return await captureRegion(appkit)
    }

    // MARK: - Window helpers

    struct WindowInfo {
        let windowID: Int
        let bounds: CGRect
    }

    private func frontmostWindowInfo() -> WindowInfo? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                    kCGNullWindowID) as? [[CFString: Any]]
        else { return nil }

        for info in list {
            guard
                let pid = info[kCGWindowOwnerPID] as? Int32, pid == app.processIdentifier,
                let wid = info[kCGWindowNumber] as? Int,
                let d   = info[kCGWindowBounds] as? [String: CGFloat],
                let cg  = CGRect(dictionaryRepresentation: d as CFDictionary)
            else { continue }

            // Convert CG rect (Y from top) to AppKit (Y from bottom of primary)
            let primaryH = NSScreen.screens.first?.frame.height ?? 0
            let appkitRect = CGRect(x: cg.minX,
                                    y: primaryH - cg.maxY,
                                    width: cg.width,
                                    height: cg.height)
            return WindowInfo(windowID: wid, bounds: appkitRect)
        }
        return nil
    }
}

// MARK: - NSScreen → CGDirectDisplayID

extension NSScreen {
    var displayID: CGDirectDisplayID {
        let key = NSDeviceDescriptionKey(rawValue: "NSScreenNumber")
        return (deviceDescription[key] as? NSNumber)?.uint32Value ?? CGMainDisplayID()
    }
}
