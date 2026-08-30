import AppKit
import SwiftUI

/// Magnifier-based color picker: click anywhere on the screen to sample that color.
final class ColorPickerWindowController: NSWindowController {

    static let shared = ColorPickerWindowController()

    private init() {
        let view = ColorPickerView()
        let vc = NSHostingController(rootView: view)
        let window = NSWindow(contentViewController: vc)
        window.title = "LumaGrab - Color Picker"
        window.setContentSize(NSSize(width: 280, height: 220))
        window.center()
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        super.init(window: window)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func showWindow(_ sender: Any?) {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

@Observable
private final class ColorPickerState {
    var pickedColor: NSColor = .white
    var hex: String = "#FFFFFF"
    var rgb: String = "R: 255  G: 255  B: 255"
    var isPickingFromScreen = false
}

private struct ColorPickerView: View {
    @State private var state = ColorPickerState()

    var body: some View {
        VStack(spacing: 16) {
            // Color swatch
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(nsColor: state.pickedColor))
                .frame(height: 60)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.3)))

            // Values
            VStack(alignment: .leading, spacing: 4) {
                label("HEX", state.hex)
                label("RGB", state.rgb)
            }
            .font(.system(.body, design: .monospaced))

            // Actions
            HStack {
                Button("Pick from screen") {
                    pickFromScreen()
                }
                .buttonStyle(.bordered)

                Button("Copy HEX") {
                    ClipboardManager.copy(string: state.hex)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(20)
    }

    private func label(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title + ":").foregroundStyle(.secondary).frame(width: 40, alignment: .leading)
            Text(value).textSelection(.enabled)
        }
    }

    private func pickFromScreen() {
        // Use NSColorSampler (macOS 10.15+)
        let sampler = NSColorSampler()
        sampler.show { [weak _state = state] color in
            guard let color = color?.usingColorSpace(.sRGB) else { return }
            _state?.pickedColor = color
            let r = Int(color.redComponent * 255)
            let g = Int(color.greenComponent * 255)
            let b = Int(color.blueComponent * 255)
            _state?.hex = String(format: "#%02X%02X%02X", r, g, b)
            _state?.rgb = "R: \(r)  G: \(g)  B: \(b)"
        }
    }
}
