import AppKit
import SwiftUI
import CryptoKit

final class HashCheckerWindowController: NSWindowController {
    static let shared: HashCheckerWindowController = {
        let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 340),
                           styleMask: [.titled, .closable, .resizable, .miniaturizable],
                           backing: .buffered, defer: false)
        win.title = "Hash Checker"
        win.center()
        let wc = HashCheckerWindowController(window: win)
        win.contentView = NSHostingView(rootView: HashCheckerView())
        return wc
    }()
    override func showWindow(_ sender: Any?) {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(sender)
    }
}

struct HashCheckerView: View {
    @State private var filePath  = ""
    @State private var md5       = ""
    @State private var sha1      = ""
    @State private var sha256    = ""
    @State private var sha512    = ""
    @State private var computing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TextField("Drop a file here or browse…", text: $filePath)
                    .textFieldStyle(.roundedBorder)
                Button("Browse…") { browse() }
                Button("Compute") { compute() }.disabled(filePath.isEmpty || computing)
            }
            if computing { ProgressView("Computing…") }
            Group {
                hashRow("MD5",    value: md5)
                hashRow("SHA-1",  value: sha1)
                hashRow("SHA-256",value: sha256)
                hashRow("SHA-512",value: sha512)
            }
            Spacer()
        }
        .padding(16)
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            guard let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                guard let url else { return }
                DispatchQueue.main.async { filePath = url.path; compute() }
            }
            return true
        }
    }

    private func hashRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label).frame(width: 70, alignment: .trailing).foregroundStyle(.secondary)
            TextField("", text: .constant(value)).textFieldStyle(.roundedBorder).font(.system(.body, design: .monospaced))
            if !value.isEmpty {
                Button { ClipboardManager.copy(string: value) } label: { Image(systemName: "doc.on.doc") }
                    .buttonStyle(.borderless)
            }
        }
    }

    private func browse() {
        let p = NSOpenPanel(); p.canChooseFiles = true; p.canChooseDirectories = false
        if p.runModal() == .OK, let url = p.url { filePath = url.path }
    }

    private func compute() {
        guard !filePath.isEmpty else { return }
        computing = true; md5 = ""; sha1 = ""; sha256 = ""; sha512 = ""
        DispatchQueue.global().async {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: filePath)) else {
                DispatchQueue.main.async { computing = false }; return
            }
            let m5  = Insecure.MD5.hash(data: data).map { String(format:"%02x",$0) }.joined()
            let s1  = Insecure.SHA1.hash(data: data).map { String(format:"%02x",$0) }.joined()
            let s256 = SHA256.hash(data: data).map { String(format:"%02x",$0) }.joined()
            let s512 = SHA512.hash(data: data).map { String(format:"%02x",$0) }.joined()
            DispatchQueue.main.async {
                md5=m5; sha1=s1; sha256=s256; sha512=s512; computing=false
            }
        }
    }
}
