import AppKit

/// Generic HTTP uploader: POST multipart/form-data to any endpoint.
/// Matches LumaGrab's "Custom Uploader" concept.
final class CustomUploader: ImageUploader {
    let name = "Custom"

    var uploadURL:    String { AppSettings.shared.customUploadURL }
    var fileFormName: String { AppSettings.shared.customFileFormName }
    var responseURL:  String { AppSettings.shared.customResponseURLPath }
    var headers:      [String: String] { AppSettings.shared.customHeaders }

    func upload(image: NSImage) async throws -> UploadResult {
        guard !uploadURL.isEmpty else { throw UploaderError.missingCredentials }
        guard let url = URL(string: uploadURL) else { throw UploaderError.invalidResponse }
        guard let data = image.pngData() else { throw UploaderError.noData }

        let boundary = "LumaGrab-\(UUID().uuidString)"
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)",
                         forHTTPHeaderField: "Content-Type")
        headers.forEach { request.setValue($1, forHTTPHeaderField: $0) }

        var body = Data()
        let fieldName = fileFormName.isEmpty ? "file" : fileFormName
        body.appendMultipart(boundary: boundary, name: fieldName,
                             data: data, mimeType: "image/png")
        body.appendMultipartEnd(boundary: boundary)
        request.httpBody = body

        let (responseData, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw UploaderError.invalidResponse
        }

        // Parse URL from response using the configured JSON path
        let urlString: String
        if !responseURL.isEmpty,
           let json = try? JSONSerialization.jsonObject(with: responseData) as? [String: Any],
           let extracted = Self.extractValue(from: json, path: responseURL) {
            urlString = extracted
        } else if let str = String(data: responseData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  URL(string: str) != nil {
            urlString = str
        } else {
            throw UploaderError.invalidResponse
        }

        guard let uploadedURL = URL(string: urlString) else { throw UploaderError.invalidResponse }
        return UploadResult(url: uploadedURL)
    }

    // Dot-separated key path extractor: "data.url" → json["data"]["url"]
    private static func extractValue(from json: [String: Any], path: String) -> String? {
        let parts = path.split(separator: ".").map(String.init)
        var current: Any = json
        for key in parts {
            guard let dict = current as? [String: Any], let val = dict[key] else { return nil }
            current = val
        }
        return current as? String
    }
}

private extension Data {
    mutating func appendMultipart(boundary: String, name: String, data: Data, mimeType: String) {
        append("--\(boundary)\r\n".data(using: .utf8)!)
        append("Content-Disposition: form-data; name=\"\(name)\"; filename=\"screenshot.png\"\r\n".data(using: .utf8)!)
        append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        append(data)
        append("\r\n".data(using: .utf8)!)
    }
    mutating func appendMultipartEnd(boundary: String) {
        append("--\(boundary)--\r\n".data(using: .utf8)!)
    }
}
