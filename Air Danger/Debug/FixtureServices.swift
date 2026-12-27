#if DEBUG
import Foundation
import UserNotifications

final class FixtureAPI: ThreatAPI {
    private static let latency: Duration = .milliseconds(700)

    private let feed: DebugFixtures.Feed
    private let registration: DebugFixtures.Registration
    private var sampleAlerts: [ThreatAlert]
    private var hasServedFeed = false
    private var arrivalCount = 0

    init(feed: DebugFixtures.Feed, registration: DebugFixtures.Registration) {
        self.feed = feed
        self.registration = registration
        sampleAlerts = SampleFeed.alerts(for: feed, now: .now)
    }

    func alerts(limit: Int, before: Int?) async throws -> [ThreatAlert] {
        if feed == .loading {
            try await Task.sleep(for: .seconds(24 * 60 * 60))
        }
        try await Task.sleep(for: Self.latency)
        if feed == .offline || ([.stale, .staleQuiet].contains(feed) && hasServedFeed) || (feed == .pagingFails && before != nil) {
            throw URLError(.notConnectedToInternet)
        }
        if feed == .incoming, before == nil, hasServedFeed,
           let arrival = SampleFeed.arrival(arrivalCount, now: .now) {
            sampleAlerts.insert(arrival, at: 0)
            arrivalCount += 1
        }
        hasServedFeed = true
        guard let before else { return Array(sampleAlerts.prefix(limit)) }
        return Array(sampleAlerts.drop { $0.id != before }.dropFirst().prefix(limit))
    }

    func register(_ registration: DeviceRegistration) async throws {
        try await Task.sleep(for: Self.latency)
        if self.registration == .failed { throw APIError.status(503) }
    }

    func updateDevice(_ prefs: DevicePrefs, token: String) async throws {
        try await Task.sleep(for: Self.latency)
    }

    func sendTestPush(token: String) async throws {
        try await Task.sleep(for: Self.latency)
        if registration == .failed { throw APIError.status(404) }
    }

    func sendFeedback(_ mark: FeedbackMark) async throws {
        try await Task.sleep(for: Self.latency)
    }

    func withdrawFeedback(alertId: Int, token: String) async throws {
        try await Task.sleep(for: Self.latency)
    }
}

final class FixtureNotificationService: NotificationService {
    private let system = SystemNotificationService()
    private var override: NotificationAccess?

    init(_ notifications: DebugFixtures.Notifications) {
        override = switch notifications {
        case .ok: .full
        case .noCritical: .withoutCritical
        case .denied: .denied
        case .undetermined: .undetermined
        case .system: nil
        }
    }

    func access() async -> NotificationAccess {
        if let override { return override }
        return await system.access()
    }

    func requestAccess() async -> NotificationAccess {
        guard let override else { return await system.requestAccess() }
        try? await Task.sleep(for: .seconds(1))
        let answer = override == .undetermined ? .full : override
        self.override = answer
        return answer
    }

    func registerForPushes() {
        Task { await AppModel.shared.handleDeviceToken(DebugFixtures.deviceToken) }
    }

    func deliver(_ content: UNNotificationContent, id: String) async throws {
        do {
            try await system.deliver(content, id: id)
        } catch where override != nil {
            // The scenario says it is allowed, whatever the simulator thinks.
        }
    }

    func withdraw(id: String) {
        system.withdraw(id: id)
    }
}
#endif
