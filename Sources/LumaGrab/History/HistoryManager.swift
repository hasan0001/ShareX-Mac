import AppKit

@MainActor
final class HistoryManager: ObservableObject {

    static let shared = HistoryManager()

    @Published private(set) var items: [HistoryItem] = []

    private let storageURL: URL = {
        let support = FileManager.default.urls(for: .applicationSupportDirectory,
                                               in: .userDomainMask).first!
        let dir = support.appendingPathComponent("LumaGrab", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("history.json")
    }()

    init() {
        load()
    }

    func add(_ item: HistoryItem) {
        items.insert(item, at: 0)
        save()
    }

    func remove(_ item: HistoryItem) {
        items.removeAll { $0.id == item.id }
        // Also delete local file if present
        if let path = item.localPath {
            try? FileManager.default.removeItem(atPath: path)
        }
        save()
    }

    func clear() {
        items.removeAll()
        try? FileManager.default.removeItem(at: storageURL)
    }

    func clearAll() {
        for item in items {
            if let path = item.localPath { try? FileManager.default.removeItem(atPath: path) }
        }
        clear()
    }

    // MARK: - Persistence

    private func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(items) {
            try? data.write(to: storageURL, options: .atomic)
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: storageURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        items = (try? decoder.decode([HistoryItem].self, from: data)) ?? []
    }
}
