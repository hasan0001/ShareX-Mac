import AppKit
import SwiftUI
import CoreImage
import Vision

final class QRCodeWindowController: NSWindowController {

    static let shared: QRCodeWindowController = {
        let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 460),
                           styleMask: [.titled, .closable, .resizable, .miniaturizable],
                           backing: .buffered, defer: false)
        win.title = "QR Code"
        win.center()
        let wc = QRCodeWindowController(window: win)
        win.contentView = NSHostingView(rootView: QRCodeView())
        return wc
    }()

    override func showWindow(_ sender: Any?) {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(sender)
    }
}

struct QRCodeView: View {
    @State private var inputText: String = ""
    @State private var qrImage: NSImage? = nil
    @State private var scannedText: String = ""

    var body: some View {
        VStack(spacing: 16) {
            Text("Generate QR Code").font(.headline)

            TextField("Enter text or URL…", text: $inputText)
                .textFieldStyle(.roundedBorder)
                .onChange(of: inputText) { _ in generateQR() }

            Button("Paste from Clipboard") {
                inputText = NSPasteboard.general.string(forType: .string) ?? ""
            }

            if let qi = qrImage {
                Image(nsImage: qi)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: 200, height: 200)
                    .border(Color.secondary.opacity(0.3))

                HStack {
                    Button("Copy Image") {
                        ClipboardManager.copy(image: qi)
                    }
                    Button("Save…") {
                        saveQRCode(qi)
                    }
                }
            }

            Divider()

            Text("Scan QR from File").font(.headline)
            Button("Open Image to Scan…") { scanFromFile() }
            if !scannedText.isEmpty {
                Text(scannedText)
                    .lineLimit(3)
                    .padding(6)
                    .background(Color(.textBackgroundColor))
                    .cornerRadius(4)
                Button("Copy Scanned Text") {
                    ClipboardManager.copy(string: scannedText)
                }
            }
        }
        .padding(20)
        .onAppear { inputText = NSPasteboard.general.string(forType: .string) ?? "" }
    }

    private func generateQR() {
        guard !inputText.isEmpty else { qrImage = nil; return }
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return }
        filter.setValue(inputText.data(using: .utf8), forKey: "inputMessage")
        filter.setValue("H", forKey: "inputCorrectionLevel")
        guard let ciOut = filter.outputImage else { return }
        let scaled = ciOut.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        let rep = NSCIImageRep(ciImage: scaled)
        let img = NSImage(size: rep.size); img.addRepresentation(rep)
        qrImage = img
    }

    private func saveQRCode(_ img: NSImage) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "QRCode.png"
        if panel.runModal() == .OK, let url = panel.url {
            img.savePNG(to: url)
        }
    }

    private func scanFromFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        guard panel.runModal() == .OK, let url = panel.url,
              let ciImage = CIImage(contentsOf: url) else { return }
        let request = VNDetectBarcodesRequest { req, _ in
            let results = req.results as? [VNBarcodeObservation] ?? []
            let text = results.compactMap(\.payloadStringValue).joined(separator: "\n")
            DispatchQueue.main.async { scannedText = text.isEmpty ? "No QR code found" : text }
        }
        request.symbologies = [.qr]
        try? VNImageRequestHandler(ciImage: ciImage).perform([request])
    }
}
