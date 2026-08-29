import AppKit

final class HistoryItem: Identifiable, ObservableObject, Codable, Hashable {

    let id: UUID
    let capturedAt: Date

    var localPath: String?
    var remoteURL: URL?
    var thumbnailData: Data?

    var thumbnail: NSImage? { thumbnailData.flatMap { NSImage(data: $0) } }
    var image: NSImage?     { thumbnail }
    var date: Date          { capturedAt }

    init(image: NSImage) {
        id = UUID()
        capturedAt = Date()
        thumbnailData = image.thumbnailData(maxDimension: 200)
    }

    // MARK: - Codable

    enum CodingKeys: String, CodingKey {
        case id, capturedAt, localPath, remoteURL, thumbnailData
    }

    required init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id           = try c.decode(UUID.self, forKey: .id)
        capturedAt   = try c.decode(Date.self, forKey: .capturedAt)
        localPath    = try c.decodeIfPresent(String.self, forKey: .localPath)
        remoteURL    = try c.decodeIfPresent(URL.self, forKey: .remoteURL)
        thumbnailData = try c.decodeIfPresent(Data.self, forKey: .thumbnailData)
    }

    static func == (lhs: HistoryItem, rhs: HistoryItem) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(capturedAt, forKey: .capturedAt)
        try c.encodeIfPresent(localPath, forKey: .localPath)
        try c.encodeIfPresent(remoteURL, forKey: .remoteURL)
        try c.encodeIfPresent(thumbnailData, forKey: .thumbnailData)
    }
}
