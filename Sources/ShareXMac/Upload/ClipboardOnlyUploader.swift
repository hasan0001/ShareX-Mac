import AppKit

/// "Uploader" that only copies the image to the clipboard - no network call.
final class ClipboardOnlyUploader: ImageUploader {
    let name = "Clipboard only"

    func upload(image: NSImage) async throws -> UploadResult {
        ClipboardManager.copy(image: image)
        // Return a fake local URL so the caller can handle it uniformly
        guard let url = URL(string: "clipboard://image") else { throw UploaderError.invalidResponse }
        return UploadResult(url: url)
    }
}
