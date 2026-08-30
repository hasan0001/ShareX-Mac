import AppKit
import ScreenCaptureKit
import AVFoundation

@available(macOS 13.0, *)
final class ScreenRecorder: NSObject, SCStreamOutput, SCStreamDelegate {

    static let shared = ScreenRecorder()

    private var stream: SCStream?
    private var assetWriter: AVAssetWriter?
    private var videoInput: AVAssetWriterInput?
    private var isRecording = false
    private var sessionStarted = false
    private var outputURL: URL?
    private var completion: ((URL?) -> Void)?

    private(set) var currentWindowID: CGWindowID?   // non-nil when recording a window
    var isRecordingWindow: Bool { currentWindowID != nil }
    var isActive: Bool { isRecording }

    /// Record a specific window (live-switchable), region, or display. windowID wins if set.
    /// `region` is in AppKit screen coordinates (origin = bottom-left of primary). Both nil = full display.
    func startRecording(windowID: CGWindowID? = nil, region: CGRect? = nil, displayID: CGDirectDisplayID? = nil,
                        completion: @escaping (URL?) -> Void) {
        guard !isRecording else { return }
        self.completion = completion
        Task { await self.startAsync(windowID: windowID, region: region, displayID: displayID) }
    }

    func stopRecording() {
        guard isRecording else { return }
        Task { await self.stopAsync() }
    }

    /// Switch the recorded window WITHOUT stopping - uses SCStream.updateContentFilter.
    func switchWindow(to windowID: CGWindowID) {
        Task { await self.switchAsync(to: windowID) }
    }

    @MainActor
    private func switchAsync(to windowID: CGWindowID) async {
        guard isRecording, let stream else { return }
        do {
            let content = try await SCShareableContent.current
            guard let win = content.windows.first(where: { $0.windowID == windowID }) else { return }
            let filter = SCContentFilter(desktopIndependentWindow: win)
            try await stream.updateContentFilter(filter)
            currentWindowID = windowID
        } catch {
            NSLog("LumaGrab: switchWindow failed: \(error.localizedDescription)")
        }
    }

    private func evenInt(_ v: CGFloat) -> Int { let i = Int(v.rounded()); return i % 2 == 0 ? i : i + 1 }

    @MainActor
    private func startAsync(windowID: CGWindowID?, region: CGRect?, displayID explicitDisplayID: CGDirectDisplayID?) async {
        do {
            let content = try await SCShareableContent.current

            let config = SCStreamConfiguration()
            config.minimumFrameInterval = CMTime(value: 1, timescale: 30)
            config.showsCursor = AppSettings.shared.recordingShowCursor

            let filter: SCContentFilter
            var outW: Int
            var outH: Int

            if let windowID, let win = content.windows.first(where: { $0.windowID == windowID }) {
                // ── Window recording (live-switchable) ──
                let scale = NSScreen.main?.backingScaleFactor ?? 2
                outW = evenInt(win.frame.width * scale)
                outH = evenInt(win.frame.height * scale)
                config.scalesToFit = true   // fit other windows into this frame when switched
                filter = SCContentFilter(desktopIndependentWindow: win)
                currentWindowID = windowID
            } else {
                // ── Display / region recording ──
                let nsScreen = explicitDisplayID.flatMap { id in NSScreen.screens.first { $0.displayID == id } }
                    ?? region.flatMap { r in NSScreen.screens.first { $0.frame.intersects(r) } }
                    ?? NSScreen.main
                let displayID = explicitDisplayID ?? nsScreen?.displayID ?? CGMainDisplayID()
                guard let display = content.displays.first(where: { $0.displayID == displayID })
                        ?? content.displays.first else { completion?(nil); return }
                let scale = nsScreen?.backingScaleFactor ?? 2
                outW = display.width
                outH = display.height
                if let r = region, let screen = nsScreen {
                    let localX = r.minX - screen.frame.minX
                    let localY = screen.frame.maxY - r.maxY     // flip to top-left origin
                    config.sourceRect = CGRect(x: localX, y: localY, width: r.width, height: r.height)
                    outW = evenInt(r.width * scale)
                    outH = evenInt(r.height * scale)
                }
                filter = SCContentFilter(display: display, excludingWindows: [])
                currentWindowID = nil
            }

            config.width  = outW
            config.height = outH

            let ts  = Int(Date().timeIntervalSince1970)
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("LumaGrab_Recording_\(ts).mp4")
            outputURL   = url
            sessionStarted = false

            let writer  = try AVAssetWriter(url: url, fileType: .mp4)
            let settings: [String: Any] = [
                AVVideoCodecKey:  AVVideoCodecType.h264,
                AVVideoWidthKey:  outW,
                AVVideoHeightKey: outH,
            ]
            let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
            input.expectsMediaDataInRealTime = true
            writer.add(input)
            guard writer.startWriting() else { completion?(nil); return }
            assetWriter = writer
            videoInput  = input

            stream = SCStream(filter: filter, configuration: config, delegate: self)
            try stream?.addStreamOutput(self, type: .screen,
                                        sampleHandlerQueue: DispatchQueue.global(qos: .userInteractive))
            try await stream?.startCapture()
            isRecording = true
        } catch {
            completion?(nil)
        }
    }

    @MainActor
    private func stopAsync() async {
        isRecording = false
        do { try await stream?.stopCapture() } catch {}
        stream = nil
        videoInput?.markAsFinished()
        await assetWriter?.finishWriting()
        let failed = assetWriter?.status == .failed
        let url = outputURL
        assetWriter = nil; videoInput = nil; outputURL = nil; sessionStarted = false; currentWindowID = nil

        // Only report a URL if the file actually exists and has content.
        if let url, !failed,
           let size = try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int,
           size > 0 {
            completion?(url)
        } else {
            completion?(nil)
        }
        completion = nil
    }

    // Called on a background queue for every captured frame
    func stream(_ stream: SCStream,
                didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
                of type: SCStreamOutputType) {
        guard type == .screen, isRecording,
              let input = videoInput, input.isReadyForMoreMediaData,
              assetWriter?.status == .writing else { return }

        // Skip frames that don't carry a complete image (idle/blank/suspended).
        // Appending those would put the writer into a .failed state.
        if let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
           let raw = attachments.first?[.status] as? Int,
           let status = SCFrameStatus(rawValue: raw),
           status != .complete {
            return
        }

        // Start the writer session on the PTS of the first COMPLETE frame.
        if !sessionStarted {
            let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
            assetWriter?.startSession(atSourceTime: pts)
            sessionStarted = true
        }
        input.append(sampleBuffer)
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        Task { @MainActor in
            guard self.completion != nil else { return }
            self.isRecording = false
            self.stream = nil
            self.videoInput?.markAsFinished()
            await self.assetWriter?.finishWriting()

            let failed = self.assetWriter?.status == .failed
            let url = self.outputURL
            self.assetWriter = nil
            self.videoInput = nil
            self.outputURL = nil
            self.sessionStarted = false
            self.currentWindowID = nil

            let callback = self.completion
            self.completion = nil
            if let url, !failed,
               let size = try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int,
               size > 0 {
                callback?(url)
            } else {
                callback?(nil)
            }
        }
    }
}
