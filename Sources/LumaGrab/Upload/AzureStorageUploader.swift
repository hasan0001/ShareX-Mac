import AppKit
import CryptoKit
import Foundation

final class AzureStorageUploader: ImageUploader {
    let name = "Azure Storage"
    var accountName:   String { AppSettings.shared.azureAccountName }
    var accountKey:    String { AppSettings.shared.azureAccountKey }
    var containerName: String { AppSettings.shared.azureContainerName }
    var customDomain:  String { AppSettings.shared.azureCustomDomain }

    func upload(image: NSImage) async throws -> UploadResult {
        guard !accountName.isEmpty, !accountKey.isEmpty, !containerName.isEmpty else {
            throw UploaderError.missingCredentials
        }
        guard let data = image.pngData() else { throw UploaderError.noData }
        let blobName = "LumaGrab_\(Int(Date().timeIntervalSince1970)).png"
        let host = customDomain.isEmpty ? "\(accountName).blob.core.windows.net" : customDomain
        guard let url = URL(string: "https://\(host)/\(containerName)/\(blobName)") else {
            throw UploaderError.invalidResponse
        }
        let dateStr = rfc1123Date()
        var req = URLRequest(url: url)
        req.httpMethod = "PUT"
        req.setValue("image/png", forHTTPHeaderField: "Content-Type")
        req.setValue("\(data.count)", forHTTPHeaderField: "Content-Length")
        req.setValue(dateStr, forHTTPHeaderField: "x-ms-date")
        req.setValue("2020-10-02", forHTTPHeaderField: "x-ms-version")
        req.setValue("BlockBlob", forHTTPHeaderField: "x-ms-blob-type")
        req.httpBody = data
        let authHeader = try buildAuthHeader(req: req, data: data, blobName: blobName)
        req.setValue(authHeader, forHTTPHeaderField: "Authorization")
        let (_, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw UploaderError.invalidResponse
        }
        return UploadResult(url: url)
    }

    private func rfc1123Date() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "GMT")
        f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"
        return f.string(from: Date())
    }

    private func buildAuthHeader(req: URLRequest, data: Data, blobName: String) throws -> String {
        guard let keyData = Data(base64Encoded: accountKey) else { throw UploaderError.invalidResponse }
        let date = req.value(forHTTPHeaderField: "x-ms-date") ?? ""
        let canonHeaders = "x-ms-blob-type:BlockBlob\nx-ms-date:\(date)\nx-ms-version:2020-10-02"
        let canonResource = "/\(accountName)/\(containerName)/\(blobName)"
        // Azure SharedKey StringToSign order: VERB, Content-Encoding, Content-Language,
        // Content-Length, Content-MD5, Content-Type, Date, If-Modified-Since, If-Match,
        // If-None-Match, If-Unmodified-Since, Range, then canonical headers + resource.
        // image/png goes in the Content-Type slot (index 5).
        let stringToSign = "PUT\n\n\n\(data.count)\n\nimage/png\n\n\n\n\n\n\n\(canonHeaders)\n\(canonResource)"
        let hmac = HMAC<SHA256>.authenticationCode(for: Data(stringToSign.utf8), using: SymmetricKey(data: keyData))
        let sig = Data(hmac).base64EncodedString()
        return "SharedKey \(accountName):\(sig)"
    }
}
