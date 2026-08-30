import AppKit
import SwiftUI

/// Hosts the SwiftUI ImageEditorView in an NSWindow.
final class ImageEditorWindowController: NSWindowController {

    // MARK: - Static entry point

    // Keep editors alive while open (a local controller would deallocate immediately).
    private static var openEditors: [ImageEditorWindowController] = []

    static func open(image: NSImage, onSave: @escaping (NSImage?) -> Void) {
        let controller = ImageEditorWindowController(image: image, onSave: onSave)
        openEditors.append(controller)
        controller.showWindow(nil)
    }

    // MARK: - Init

    private init(image: NSImage, onSave: @escaping (NSImage?) -> Void) {
        let viewModel = ImageEditorViewModel(image: image)

        var releaseSelf: (() -> Void)? = nil
        let hostingVC = NSHostingController(
            rootView: ImageEditorView(viewModel: viewModel) { result in
                onSave(result)
                releaseSelf?()
            }
        )

        let imageSize = image.size
        let window = NSWindow(contentViewController: hostingVC)
        window.title = "LumaGrab - Image Editor"
        window.setContentSize(NSSize(width: min(imageSize.width, 1400),
                                     height: min(imageSize.height + 80, 900)))
        window.center()
        window.styleMask = [.titled, .closable, .resizable, .miniaturizable]

        super.init(window: window)

        // Allow the SwiftUI callback to drop our retained reference once done.
        releaseSelf = { [weak self] in
            guard let self else { return }
            self.window?.close()
            ImageEditorWindowController.openEditors.removeAll { $0 === self }
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    override func showWindow(_ sender: Any?) {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
