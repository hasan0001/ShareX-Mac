import AppKit
import Foundation

final class PastebinUploader: ImageUploader {
    let name = "Pastebin"
    var apiKey: String { AppSettings.shared.pastebinAPIKey }

    func upload(image: NSImage) async throws -> UploadResult {
        guard !apiKey.isEmpty else { throw UploaderError.missingCredentials }
        guard let data = image.pngData() else { throw UploaderError.noData }
        let b64 = data.base64EncodedString()
        let paste = "data:image/png;base64,\(b64)"
        let comps = URLComponents(string: "https://pastebin.com/api/api_post.php")!
        var req = URLRequest(url: comps.url!)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let body = "api_dev_key=\(apiKey)&api_option=paste&api_paste_code=\(paste.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")&api_paste_name=LumaGrab+Screenshot&api_paste_expire_date=N"
        req.httpBody = body.data(using: .utf8)
        let (respData, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let urlStr = String(data: respData, encoding: .utf8),
              urlStr.hasPrefix("https://"),
              let url = URL(string: urlStr) else { throw UploaderError.invalidResponse }
        return UploadResult(url: url)
    }
}
