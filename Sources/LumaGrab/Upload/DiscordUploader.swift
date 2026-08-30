import AppKit
import Foundation

final class DiscordUploader: ImageUploader {
    let name = "Discord Webhook"
    var webhookURL: String { AppSettings.shared.discordWebhookURL }

    func upload(image: NSImage) async throws -> UploadResult {
        guard !webhookURL.isEmpty else { throw UploaderError.missingCredentials }
        // ?wait=true makes Discord return the message JSON (with the attachment URL)
        // instead of an empty 204 response.
        var urlStr = webhookURL
        if !urlStr.contains("wait=") {
            urlStr += urlStr.contains("?") ? "&wait=true" : "?wait=true"
        }
        guard let url = URL(string: urlStr) else { throw UploaderError.missingCredentials }
        guard let data = image.pngData() else { throw UploaderError.noData }
        let filename = "screenshot_\(Int(Date().timeIntervalSince1970)).png"
        let boundary = "LumaGrab-\(UUID().uuidString)"
        var body = Data()
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: image/png\r\n\r\n".data(using: .utf8)!)
        body.append(data)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.httpBody = body
        let (respData, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: respData) as? [String: Any],
              let attachments = json["attachments"] as? [[String: Any]],
              let first = attachments.first,
              let attURLStr = first["url"] as? String,
              let resultURL = URL(string: attURLStr) else {
            throw UploaderError.invalidResponse
        }
        return UploadResult(url: resultURL)
    }
}
