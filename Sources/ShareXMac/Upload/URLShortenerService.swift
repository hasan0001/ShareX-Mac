import Foundation

struct URLShortenerService {
    static func shorten(_ url: URL) async -> URL? {
        guard let encoded = url.absoluteString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let apiURL = URL(string: "https://tinyurl.com/api-create.php?url=\(encoded)") else { return nil }
        guard let (data, resp) = try? await URLSession.shared.data(from: apiURL),
              let http = resp as? HTTPURLResponse, http.statusCode == 200,
              let short = String(data: data, encoding: .utf8),
              let shortURL = URL(string: short.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
        return shortURL
    }
}
