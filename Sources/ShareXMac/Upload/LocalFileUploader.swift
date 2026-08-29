import AppKit

/// "Uploader" that saves to a local directory and returns a file:// URL.
final class LocalFileUploader: ImageUploader {
    let name = "Save to file"

    func upload(image: NSImage) async throws -> UploadResult {
        let url = FileManager.default.captureURL(for: UUID())
        image.savePNG(to: url)
        return UploadResult(url: url)
    }
}
