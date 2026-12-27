import Foundation

enum AppConfig {
    static let baseURL = URL(string: "https://airdanger-api.comeodore.services")!

    static let apiKey: String? = nil

    static func channelURL(_ name: String) -> URL {
        URL(string: "https://t.me/\(name)")!
    }

    static func channelDeepLink(_ name: String) -> URL? {
        URL(string: "tg://resolve?domain=\(name)")
    }

    static func postURL(_ name: String, post: Int) -> URL {
        URL(string: "https://t.me/\(name)/\(post)")!
    }

    static func postDeepLink(_ name: String, post: Int) -> URL? {
        URL(string: "tg://resolve?domain=\(name)&post=\(post)")
    }
}
