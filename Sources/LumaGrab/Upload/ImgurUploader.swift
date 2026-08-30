import AppKit

/// Uploads images to Imgur using their anonymous image upload API.
final class ImgurUploader: ImageUploader {

    let name = "Imgur"

    private let clientID: String

    init(clientID: String = "") {
        self.clientID = clientID
    }

    func upload(image: NSImage) async throws -> UploadResult {
        guard !clientID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw UploaderError.missingCredentials
        }
        guard let pngData = image.pngData() else { throw UploaderError.noData }

        var request = URLRequest(url: URL(string: "https://api.imgur.com/3/image")!)
        request.httpMethod = "POST"
        request.setValue("Client-ID \(clientID)", forHTTPHeaderField: "Authorization")

        let boundary = UUID().uuidString
        request.setValue("multipart/form-data; boundary=\(boundary)",
                         forHTTPHeaderField: "Content-Type")

        var body = Data()
        body.appendMultipart(boundary: boundary, name: "image", data: pngData, mimeType: "image/png")
        body.appendMultipartEnd(boundary: boundary)
        request.httpBody = body

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw UploaderError.invalidResponse
        }

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard
            let dataDict = json?["data"] as? [String: Any],
            let link = dataDict["link"] as? String,
            let url = URL(string: link)
        else { throw UploaderError.invalidResponse }

        let deleteHash = dataDict["deletehash"] as? String
        let deleteURL = deleteHash.flatMap {
            URL(string: "https://imgur.com/delete/\($0)")
        }

        return UploadResult(url: url, deleteURL: deleteURL)
    }
}

// MARK: - Helpers

private extension Data {
    mutating func appendMultipart(boundary: String, name: String,
                                  data: Data, mimeType: String) {
        append("--\(boundary)\r\n".data(using: .utf8)!)
        append("Content-Disposition: form-data; name=\"\(name)\"; filename=\"image.png\"\r\n"
            .data(using: .utf8)!)
        append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        append(data)
        append("\r\n".data(using: .utf8)!)
    }

    mutating func appendMultipartEnd(boundary: String) {
        append("--\(boundary)--\r\n".data(using: .utf8)!)
    }
}
