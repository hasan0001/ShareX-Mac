import AppKit
import Foundation

final class GitHubGistUploader: ImageUploader {
    let name = "GitHub Gist"
    var token: String { AppSettings.shared.githubToken }
    var isPublic: Bool { AppSettings.shared.gistPublic }

    func upload(image: NSImage) async throws -> UploadResult {
        guard !token.isEmpty else { throw UploaderError.missingCredentials }
        guard let data = image.pngData() else { throw UploaderError.noData }
        let b64 = data.base64EncodedString()
        let filename = "LumaGrab_\(Int(Date().timeIntervalSince1970)).png"
        let htmlContent = "<img src=\"data:image/png;base64,\(b64)\" />"
        let body: [String: Any] = [
            "description": "LumaGrab Screenshot",
            "public": isPublic,
            "files": [filename + ".html": ["content": htmlContent]]
        ]
        var req = URLRequest(url: URL(string: "https://api.github.com/gists")!)
        req.httpMethod = "POST"
        req.setValue("token \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data2, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw UploaderError.invalidResponse
        }
        guard let json = try JSONSerialization.jsonObject(with: data2) as? [String: Any],
              let htmlURL = json["html_url"] as? String,
              let url = URL(string: htmlURL) else { throw UploaderError.invalidResponse }
        return UploadResult(url: url)
    }
}
