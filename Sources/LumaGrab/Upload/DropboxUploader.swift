import AppKit

/// Uploads to Dropbox using the Files API with a Personal Access Token.
final class DropboxUploader: ImageUploader {
    let name = "Dropbox"

    var accessToken: String { AppSettings.shared.dropboxAccessToken }
    var uploadPath: String { AppSettings.shared.dropboxUploadPath }

    func upload(image: NSImage) async throws -> UploadResult {
        guard !accessToken.isEmpty else { throw UploaderError.missingCredentials }
        guard let data = image.pngData() else { throw UploaderError.noData }

        let filename = "LumaGrab_\(Int(Date().timeIntervalSince1970)).png"
        let path = (uploadPath.hasSuffix("/") ? uploadPath : uploadPath + "/") + filename

        // 1. Upload the file
        var uploadReq = URLRequest(url: URL(string: "https://content.dropboxapi.com/2/files/upload")!)
        uploadReq.httpMethod = "POST"
        uploadReq.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        uploadReq.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")

        let apiArg = #"{"path":"\#(path)","mode":"add","autorename":true}"#
        uploadReq.setValue(apiArg, forHTTPHeaderField: "Dropbox-API-Arg")
        uploadReq.httpBody = data

        let (uploadData, uploadResp) = try await URLSession.shared.data(for: uploadReq)
        guard let http = uploadResp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let msg = String(data: uploadData, encoding: .utf8) ?? "unknown"
            throw UploaderError.apiError(msg)
        }

        // 2. Create a shared link
        var shareReq = URLRequest(url: URL(string: "https://api.dropboxapi.com/2/sharing/create_shared_link_with_settings")!)
        shareReq.httpMethod = "POST"
        shareReq.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        shareReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        shareReq.httpBody = try JSONSerialization.data(withJSONObject: ["path": path])

        let (shareData, _) = try await URLSession.shared.data(for: shareReq)
        let shareJSON = try JSONSerialization.jsonObject(with: shareData) as? [String: Any]

        guard let urlString = shareJSON?["url"] as? String,
              var url = URL(string: urlString) else {
            throw UploaderError.invalidResponse
        }

        // Convert Dropbox share link to direct download link
        var comps = URLComponents(url: url, resolvingAgainstBaseURL: false)!
        comps.queryItems = [URLQueryItem(name: "dl", value: "1")]
        url = comps.url ?? url

        return UploadResult(url: url)
    }
}
