import AppKit

// MARK: - Protocol

protocol ImageUploader {
    var name: String { get }
    func upload(image: NSImage) async throws -> UploadResult
}

// MARK: - Result

struct UploadResult {
    let url: URL
    let deleteURL: URL?
    let thumbnailURL: URL?

    init(url: URL, deleteURL: URL? = nil, thumbnailURL: URL? = nil) {
        self.url = url
        self.deleteURL = deleteURL
        self.thumbnailURL = thumbnailURL
    }
}

// MARK: - Errors

enum UploaderError: LocalizedError {
    case noData
    case invalidResponse
    case apiError(String)
    case missingCredentials

    var errorDescription: String? {
        switch self {
        case .noData:             return "Could not get image data"
        case .invalidResponse:    return "Invalid server response"
        case .apiError(let msg):  return "API error: \(msg)"
        case .missingCredentials: return "Missing API credentials — check Settings"
        }
    }
}
