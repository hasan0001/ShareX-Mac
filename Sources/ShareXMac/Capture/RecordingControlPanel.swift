import AppKit
import SwiftUI

/// Small floating control shown while recording: switch the recorded window live, or stop.
final class RecordingControlPanel {

    static let shared = RecordingControlPanel()
    private var panel: NSPanel?

    private init() {}

    func show(canSwitch: Bool) {
        hide()
        let content = NSHostingView(rootView: RecordingControlsView(canSwitch: canSwitch))
        content.frame = NSRect(x: 0, y: 0, width: canSwitch ? 320 : 180, height: 48)

        let p = NSPanel(contentRect: content.frame,
                        styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        p.isFloatingPanel = true
        p.level = .floating
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.contentView = content
        p.ignoresMouseEvents = false

        // Top-center, just below the menu bar.
        if let screen = NSScreen.main {
            let f = screen.visibleFrame
            p.setFrameOrigin(NSPoint(x: f.midX - content.frame.width / 2,
                                     y: f.maxY - content.frame.height - 8))
        }
        p.orderFrontRegardless()
        panel = p
    }

    func hide() {
        panel?.orderOut(nil)
        panel = nil
    }
}

private struct RecordingControlsView: View {
    let canSwitch: Bool
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(Color.red)
                .frame(width: 10, height: 10)
                .opacity(pulse ? 0.3 : 1)
                .animation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true), value: pulse)
            Text("Recording").font(.callout).bold()

            if canSwitch {
                Button {
                    CaptureCoordinator.shared.switchRecordingWindow()
                } label: {
                    Label("Switch Window", systemImage: "rectangle.2.swap")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Button {
                CaptureCoordinator.shared.stopRecording()
            } label: {
                Label("Stop", systemImage: "stop.fill")
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().stroke(Color.secondary.opacity(0.25)))
        .onAppear { pulse = true }
    }
}
