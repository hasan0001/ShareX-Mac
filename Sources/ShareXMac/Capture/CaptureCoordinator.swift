import AppKit
import ServiceManagement

final class CaptureCoordinator: ObservableObject {

    static let shared = CaptureCoordinator()

    enum CaptureType {
        case fullScreen, activeWindow, region, windowPicker, lastRegion
    }

    @Published var isRecording = false
    @Published var hasLastRegion = false

    private let screenCapture = ScreenCaptureManager()

    private enum RecordingSource {
        case windowOrArea
        case fullScreen
    }

    // MARK: - Capture dispatch

    private var captureInProgress = false

    func capture(_ type: CaptureType) {
        // Guard against double-triggering (rapid clicks / overlapping hotkey+menu).
        guard !captureInProgress else { return }
        captureInProgress = true

        Task { @MainActor in
            defer { captureInProgress = false }
            let delay: UInt64
            switch type {
            case .region, .windowPicker: delay = 300_000_000
            case .fullScreen:            delay = 500_000_000
            case .activeWindow:          delay = 400_000_000
            case .lastRegion:            delay = 300_000_000
            }
            try? await Task.sleep(nanoseconds: delay)

            switch type {
            case .fullScreen:
                if let img = await screenCapture.captureFullScreen() { finish(img) }
                else { CGRequestScreenCaptureAccess() }

            case .activeWindow:
                if let img = await screenCapture.captureActiveWindow() { finish(img) }
                else { CGRequestScreenCaptureAccess() }

            case .region:
                await captureWithOverlay(hint: "Drag to select a region, or click a window — Esc to cancel")

            case .windowPicker:
                await captureWithOverlay(hint: "Click a window to capture it, or drag a region — Esc to cancel")

            case .lastRegion:
                let r = AppSettings.shared.lastCaptureRegion
                guard r.width > 4, r.height > 4 else { return }
                if let img = await screenCapture.captureRegion(r) { finish(img) }
            }
        }
    }

    // MARK: - Screen recording

    /// Ask whether to record a window/area or a full display, then start the chosen mode.
    func startRecording() {
        guard #available(macOS 13.0, *) else { return }
        guard !isRecording else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)   // let the menu close
            guard let source = self.selectRecordingSource() else { return }
            switch source {
            case .windowOrArea:
                await self.startWindowOrAreaRecording()
            case .fullScreen:
                guard let screen = self.selectScreenForRecording() else { return }
                self.beginRecording(windowID: nil, region: nil, displayID: screen.displayID)
            }
        }
    }

    @MainActor
    private func startWindowOrAreaRecording() async {
        let selection: RegionCaptureWindowController.Selection? = await withCheckedContinuation { cont in
            RegionCaptureWindowController.show(
                hint: "Click a window (you can switch it later) or drag an area to record — Esc to cancel"
            ) { sel in cont.resume(returning: sel) }
        }
        guard let selection else { return }   // user cancelled
        beginRecording(windowID: selection.windowID, region: selection.rect)
    }

    /// Switch the recorded window mid-recording, without stopping.
    func switchRecordingWindow() {
        guard #available(macOS 13.0, *), isRecording else { return }
        Task { @MainActor in
            let selection: RegionCaptureWindowController.Selection? = await withCheckedContinuation { cont in
                RegionCaptureWindowController.show(
                    hint: "Click the window to switch the recording to — Esc to keep current"
                ) { sel in cont.resume(returning: sel) }
            }
            guard let id = selection?.windowID else { return }
            ScreenRecorder.shared.switchWindow(to: id)
        }
    }

    private func beginRecording(windowID: CGWindowID?, region: CGRect?, displayID: CGDirectDisplayID? = nil) {
        guard #available(macOS 13.0, *) else { return }
        isRecording = true
        RecordingControlPanel.shared.show(canSwitch: windowID != nil)
        ScreenRecorder.shared.startRecording(windowID: windowID, region: region, displayID: displayID) { [weak self] tempURL in
            DispatchQueue.main.async {
                self?.isRecording = false
                RecordingControlPanel.shared.hide()
                guard let tempURL else {
                    NotificationManager.post(error: NSError(domain: "ShareX", code: 2, userInfo: [
                        NSLocalizedDescriptionKey: "Screen recording failed. Grant Screen Recording permission in System Settings."
                    ]))
                    return
                }
                // Move the recording from temp into the user's save folder.
                let base = URL(fileURLWithPath: AppSettings.shared.saveDirectory)
                let monthFmt = DateFormatter()
                monthFmt.locale = Locale(identifier: "en_US_POSIX")
                monthFmt.dateFormat = "yyyy-MM"
                let dir = base.appendingPathComponent(monthFmt.string(from: Date()), isDirectory: true)
                try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                let dest = dir.appendingPathComponent(tempURL.lastPathComponent)
                let finalURL: URL
                if (try? FileManager.default.moveItem(at: tempURL, to: dest)) != nil {
                    finalURL = dest
                } else {
                    finalURL = tempURL
                }
                NotificationManager.post(savedTo: finalURL)
                if AppSettings.shared.recordingOpenAfterStop {
                    NSWorkspace.shared.open(finalURL)
                }
            }
        }
    }

    @MainActor
    private func selectScreenForRecording() -> NSScreen? {
        let screens = NSScreen.screens
        guard screens.count > 1 else { return screens.first ?? NSScreen.main }

        let alert = NSAlert()
        alert.messageText = "Record Full Screen"
        alert.informativeText = "Choose which display to record."
        alert.alertStyle = .informational

        for (index, screen) in screens.enumerated() {
            let size = screen.frame.size
            let mainSuffix = screen == NSScreen.main ? " (Main)" : ""
            alert.addButton(withTitle: String(
                format: "Display %d%@ - %.0f x %.0f",
                index + 1,
                mainSuffix,
                size.width,
                size.height
            ))
        }
        alert.addButton(withTitle: "Cancel")

        let response = alert.runModal()
        let selectedIndex = response.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
        guard screens.indices.contains(selectedIndex) else { return nil }
        return screens[selectedIndex]
    }

    @MainActor
    private func selectRecordingSource() -> RecordingSource? {
        let alert = NSAlert()
        alert.messageText = "Screen Recording"
        alert.informativeText = "Choose what you want to record."
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Window or Area")
        alert.addButton(withTitle: "Full Screen")
        alert.addButton(withTitle: "Cancel")

        switch alert.runModal() {
        case .alertFirstButtonReturn:
            return .windowOrArea
        case .alertSecondButtonReturn:
            return .fullScreen
        default:
            return nil
        }
    }

    func stopRecording() {
        guard #available(macOS 13.0, *) else { return }
        ScreenRecorder.shared.stopRecording()
    }

    // MARK: - Upload from clipboard / file

    func uploadFromClipboard() {
        guard let img = NSPasteboard.general.readObjects(forClasses: [NSImage.self])?.first as? NSImage else {
            return
        }
        Task { @MainActor in processCapture(img) }
    }

    func uploadFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url,
              let img = NSImage(contentsOf: url) else { return }
        Task { @MainActor in processCapture(img) }
    }

    // MARK: - OCR

    func captureForOCR() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 500_000_000)
            await captureRegionForOCR()
        }
    }

    @MainActor
    private func captureRegionForOCR() async {
        let image: NSImage? = await withCheckedContinuation { cont in
            RegionCaptureWindowController.show(hint: "Select text area for OCR — Esc to cancel") { [weak self] sel in
                guard let self, let rect = sel?.rect else { cont.resume(returning: nil); return }
                Task {
                    let img = await self.screenCapture.captureRegion(rect)
                    cont.resume(returning: img)
                }
            }
        }
        guard let image else { return }
        OCRManager.recognizeAndCopy(image: image)
    }

    // MARK: - Region / window capture (unified overlay)

    @MainActor
    private func captureWithOverlay(hint: String) async {
        let selection: RegionCaptureWindowController.Selection? = await withCheckedContinuation { cont in
            RegionCaptureWindowController.show(hint: hint) { sel in cont.resume(returning: sel) }
        }
        guard let rect = selection?.rect else { return }   // cancelled
        AppSettings.shared.lastCaptureRegion = rect
        hasLastRegion = true
        if let image = await screenCapture.captureRegion(rect) { finish(image) }
    }

    // MARK: - Post-capture pipeline

    @MainActor
    func finish(_ image: NSImage) {
        if AppSettings.shared.openEditorAfterCapture {
            openEditor(for: image)
        } else {
            processCapture(image)
        }
    }

    @MainActor
    func processCapture(_ image: NSImage, sourceURL: URL? = nil) {
        let settings = AppSettings.shared
        let item = HistoryItem(image: image)

        if settings.copyToClipboardAfterCapture {
            ClipboardManager.copy(image: image)
        }

        var savedURL: URL?
        if settings.saveToFileAfterCapture {
            let url = FileManager.default.captureURL(for: item.id)
            if image.savePNG(to: url) {
                item.localPath = url.path
                savedURL = url
                NotificationManager.post(savedTo: url)

                if settings.copyFilePathAfterCapture {
                    ClipboardManager.copy(string: url.path)
                }
                if settings.showInFinderAfterCapture {
                    NSWorkspace.shared.selectFile(url.path, inFileViewerRootedAtPath: "")
                }
            } else {
                NotificationManager.post(error: NSError(domain: "ShareX", code: 1, userInfo: [
                    NSLocalizedDescriptionKey: "Could not save screenshot to \(url.deletingLastPathComponent().path). Check the save folder in Settings."
                ]))
            }
        }

        if let uploader = UploaderManager.shared.activeUploader, settings.uploadAfterCapture {
            Task { @MainActor in
                do {
                    let result = try await uploader.upload(image: image)
                    var finalURL = result.url
                    if settings.shortenURLAfterUpload,
                       let short = await URLShortenerService.shorten(result.url) {
                        finalURL = short
                    }
                    item.remoteURL = finalURL
                    if settings.copyLinkAfterUpload {
                        ClipboardManager.copy(string: finalURL.absoluteString)
                    }
                    if settings.openBrowserAfterUpload {
                        NSWorkspace.shared.open(finalURL)
                    }
                    NotificationManager.post(uploadSuccess: finalURL)
                } catch {
                    NotificationManager.post(error: error)
                }
                HistoryManager.shared.add(item)
            }
        } else {
            HistoryManager.shared.add(item)
        }
    }

    // MARK: - Editor

    @MainActor
    func openEditor(for image: NSImage) {
        ImageEditorWindowController.open(image: image) { [weak self] edited in
            guard let self else { return }
            // Process the edited image if the user saved; otherwise fall back to the
            // original so a capture is never silently discarded.
            Task { @MainActor in self.processCapture(edited ?? image) }
        }
    }
}
