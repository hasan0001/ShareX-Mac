import AppKit

// MARK: - NSImage helpers

extension NSImage {

    func pngData() -> Data? {
        guard let tiff = tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
        return bitmap.representation(using: .png, properties: [:])
    }

    func jpegData(compressionFactor: CGFloat = 0.9) -> Data? {
        guard let tiff = tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
        return bitmap.representation(using: .jpeg,
                                     properties: [.compressionFactor: compressionFactor])
    }

    func thumbnailData(maxDimension: CGFloat) -> Data? {
        let scale = min(maxDimension / size.width, maxDimension / size.height, 1)
        let thumbSize = NSSize(width: size.width * scale, height: size.height * scale)
        let thumb = NSImage(size: thumbSize)
        thumb.lockFocus()
        draw(in: NSRect(origin: .zero, size: thumbSize),
             from: NSRect(origin: .zero, size: size),
             operation: .copy, fraction: 1)
        thumb.unlockFocus()
        return thumb.pngData()
    }

    @discardableResult
    func savePNG(to url: URL) -> Bool {
        guard let data = pngData() else {
            NSLog("LumaGrab: savePNG failed - no PNG data")
            return false
        }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            NSLog("LumaGrab: savePNG failed writing to \(url.path): \(error.localizedDescription)")
            return false
        }
    }
}

// MARK: - FileManager helpers

extension FileManager {

    /// Builds a LumaGrab-style path: <saveDir>/yyyy-MM/LumaGrab_yyyy-MM-dd_HH-mm-ss.png
    func captureURL(for id: UUID) -> URL {
        let base = URL(fileURLWithPath: AppSettings.shared.saveDirectory)

        let monthFmt = DateFormatter()
        monthFmt.locale = Locale(identifier: "en_US_POSIX")
        monthFmt.dateFormat = "yyyy-MM"
        let dir = base.appendingPathComponent(monthFmt.string(from: Date()), isDirectory: true)
        try? createDirectory(at: dir, withIntermediateDirectories: true)

        let nameFmt = DateFormatter()
        nameFmt.locale = Locale(identifier: "en_US_POSIX")
        nameFmt.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        // Include short id suffix to avoid collisions within the same second.
        let suffix = String(id.uuidString.prefix(4))
        return dir.appendingPathComponent("LumaGrab_\(nameFmt.string(from: Date()))_\(suffix).png")
    }
}
