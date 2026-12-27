import Foundation

struct FeedCache {
    struct Snapshot: Codable, Equatable {
        let refreshedAt: Date
        let alerts: [ThreatAlert]
    }

    var url = URL.cachesDirectory.appending(path: "feed.json")

    func load() -> Snapshot? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Snapshot.self, from: data)
    }

    func save(_ snapshot: Snapshot) throws {
        try JSONEncoder().encode(snapshot).write(to: url, options: .atomic)
    }
}
