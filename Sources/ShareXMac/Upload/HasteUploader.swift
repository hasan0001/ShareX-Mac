import AppKit
import Foundation

final class HasteUploader: ImageUploader {
    let name = "Hastebin"
    var serverURL: String { AppSettings.shared.hasteServerURL.isEmpty ? "https://hastebin.com" : AppSettings.shared.hasteServerURL }

    func upload(image: NSImage) async throws -> UploadResult {
        guard let data = image.pngData() else { throw UploaderError.noData }
        let b64 = data.base64EncodedString()
        let content = "data:image/png;base64,\(b64)"
        var req = URLRequest(url: URL(string: "\(serverURL)/documents")!)
        req.httpMethod = "POST"
        req.httpBody = content.data(using: .utf8)
        let (respData, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: respData) as? [String: Any],
              let key = json["key"] as? String,
              let url = URL(string: "\(serverURL)/\(key)") else { throw UploaderError.invalidResponse }
        return UploadResult(url: url)
    }
}
