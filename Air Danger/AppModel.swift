import ActivityKit
import Foundation
import Observation
import os
import UIKit
import UserNotifications

enum AlertsFeed: Equatable {
    case loading
    case loaded([ThreatAlert])
    case unavailable
}

@Observable
final class AppModel {
    static let shared = AppModel()

    enum Tab: Hashable {
        case threats
        case settings
    }

    private static let alertsPage = 50

    static let minCriticalVolume = 0.0
    static let defaultCriticalVolume = 1.0

    private let api = APIClient()
    private let logger = Logger(subsystem: "comeodore.airdanger", category: "app")
    private let defaults = UserDefaults.standard

    private init() {
        notificationsEnabled = defaults.object(forKey: "notificationsEnabled") as? Bool ?? true
        warningsEnabled = defaults.object(forKey: "warningsEnabled") as? Bool ?? true
        let storedSound = defaults.string(forKey: "alertSound") ?? "alert.caf"
        alertSound = AlertSound.choices.contains { $0.file == storedSound }
            ? storedSound : "alert.caf"
        theme = AppTheme(rawValue: defaults.string(forKey: "theme") ?? "") ?? .system
        criticalAlertsEnabled = defaults.bool(forKey: "criticalAlertsEnabled")
        let storedVolume = defaults.object(forKey: "criticalVolume") as? Double
            ?? Self.defaultCriticalVolume
        criticalVolume = min(Self.defaultCriticalVolume,
                             max(Self.minCriticalVolume, storedVolume))
        loadMarks()
    }

    var onboarded: Bool {
        get { defaults.bool(forKey: "onboarded") }
        set { defaults.set(newValue, forKey: "onboarded") }
    }

    private var deviceToken: String? {
        get { defaults.string(forKey: "deviceToken") }
        set { defaults.set(newValue, forKey: "deviceToken") }
    }

    var notificationsEnabled: Bool {
        didSet { defaults.set(notificationsEnabled, forKey: "notificationsEnabled") }
    }

    var warningsEnabled: Bool {
        didSet { defaults.set(warningsEnabled, forKey: "warningsEnabled") }
    }

    var alertSound: String {
        didSet { defaults.set(alertSound, forKey: "alertSound") }
    }

    var theme: AppTheme {
        didSet { defaults.set(theme.rawValue, forKey: "theme") }
    }

    private(set) var criticalAlertsEnabled: Bool {
        didSet { defaults.set(criticalAlertsEnabled, forKey: "criticalAlertsEnabled") }
    }

    var criticalVolume: Double {
        didSet { defaults.set(criticalVolume, forKey: "criticalVolume") }
    }

    func setWarnings(_ enabled: Bool) async {
        warningsEnabled = enabled
        defaults.set(true, forKey: "prefsDirty")
        await syncPrefs()
    }

    func setSound(_ file: String) async {
        alertSound = file
        defaults.set(true, forKey: "prefsDirty")
        await syncPrefs()
    }

    func commitCriticalVolume() async {
        defaults.set(true, forKey: "prefsDirty")
        await syncPrefs()
    }

    func syncPrefs() async {
        guard defaults.bool(forKey: "prefsDirty"),
              defaults.bool(forKey: "deviceRegistered"),
              let token = deviceToken else { return }
        do {
            try await api.updateDevice(devicePrefs, token: token)
            defaults.set(false, forKey: "prefsDirty")
            logger.info("device prefs synced")
        } catch APIError.status(404) {
            logger.warning("prefs sync got 404, re-registering device")
            defaults.set(false, forKey: "deviceRegistered")
            await MainActor.run {
                UIApplication.shared.registerForRemoteNotifications()
            }
        } catch {
            logger.error("prefs sync failed: \(error)")
        }
    }

    private var devicePrefs: DevicePrefs {
        DevicePrefs(
            warnings: warningsEnabled,
            sound: alertSound,
            critical: criticalAlertsEnabled,
            criticalVolume: criticalVolume,
            laStartToken: defaults.string(forKey: "laStartToken"),
            laUpdateToken: defaults.string(forKey: "laUpdateToken")
        )
    }

    func storeLiveActivityToken(_ token: String, key: String) async {
        guard defaults.string(forKey: key) != token else { return }
        defaults.set(token, forKey: key)
        defaults.set(true, forKey: "prefsDirty")
        logger.info("live activity token updated: \(key)")
        await syncPrefs()
    }

    var alertsFeed: AlertsFeed = .loading
    var selectedTab: Tab = .threats
    private(set) var alertsExhausted = false
    private var loadingMoreAlerts = false

    // The server orders the feed by (ts, id), newest first; ids alone are not in that
    // order (the edge reports some rows late), so pages are merged by position and id.
    static func isOlder(_ alert: ThreatAlert, than other: ThreatAlert) -> Bool {
        alert.ts != other.ts ? alert.ts < other.ts : alert.id < other.id
    }

    static func merged(fresh page: [ThreatAlert], over existing: [ThreatAlert]) -> [ThreatAlert] {
        guard let oldest = page.last else { return page }
        let ids = Set(page.map(\.id))
        return page + existing.filter { !ids.contains($0.id) && isOlder($0, than: oldest) }
    }

    static func appended(_ page: [ThreatAlert], to current: [ThreatAlert]) -> [ThreatAlert] {
        let ids = Set(current.map(\.id))
        return current + page.filter { !ids.contains($0.id) }
    }

    func refreshAlerts() async {
        do {
            let page = try await api.alerts(limit: Self.alertsPage)
            if case .loaded(let existing) = alertsFeed, !page.isEmpty {
                alertsFeed = .loaded(Self.merged(fresh: page, over: existing))
            } else {
                alertsFeed = .loaded(page)
                alertsExhausted = page.count < Self.alertsPage
            }
        } catch {
            logger.error("alerts refresh failed: \(error)")
            if case .loaded = alertsFeed {} else {
                alertsFeed = .unavailable
            }
        }
    }

    func loadMoreAlerts() async {
        guard case .loaded(let alerts) = alertsFeed, let last = alerts.last,
              !alertsExhausted, !loadingMoreAlerts else { return }
        loadingMoreAlerts = true
        defer { loadingMoreAlerts = false }
        do {
            let page = try await api.alerts(limit: Self.alertsPage, before: last.id)
            alertsExhausted = page.count < Self.alertsPage
            if case .loaded(let current) = alertsFeed {
                alertsFeed = .loaded(Self.appended(page, to: current))
            }
        } catch {
            logger.error("alerts page failed: \(error)")
        }
    }

    @MainActor
    func openChannel(_ channel: String) {
        open(web: AppConfig.channelURL(channel), app: AppConfig.channelDeepLink(channel))
    }

    @MainActor
    func openPost(of alert: ThreatAlert) {
        guard let post = alert.msgId else {
            openChannel(alert.channel)
            return
        }
        open(web: AppConfig.postURL(alert.channel, post: post),
             app: AppConfig.postDeepLink(alert.channel, post: post))
    }

    @MainActor
    private func open(web: URL, app: URL?) {
        guard let app else {
            UIApplication.shared.open(web)
            return
        }
        UIApplication.shared.open(app) { opened in
            if !opened {
                UIApplication.shared.open(web)
            }
        }
    }

    // MARK: "Wrong" marks

    enum MarkOutcome {
        case done
        case notRegistered
        case underReview
        case failed
    }

    /// Marks this device sent, by feed id; kept locally so the feed can show them.
    private(set) var marks: [Int: Verdict] = [:]

    private func loadMarks() {
        let stored = defaults.dictionary(forKey: "feedbackMarks") as? [String: String] ?? [:]
        marks = Dictionary(uniqueKeysWithValues: stored.compactMap { entry -> (Int, Verdict)? in
            guard let id = Int(entry.key), let verdict = Verdict(rawValue: entry.value) else {
                return nil
            }
            return (id, verdict)
        })
    }

    private func storeMarks() {
        let stored = Dictionary(uniqueKeysWithValues: marks.map { entry -> (String, String) in
            (String(entry.key), entry.value.rawValue)
        })
        defaults.set(stored, forKey: "feedbackMarks")
    }

    /// Sends "this should have been `expected`" for a feed entry. The mark is bound to
    /// this device's push token, so it needs a registered device.
    func mark(_ alert: ThreatAlert, as expected: Verdict) async -> MarkOutcome {
        guard let token = deviceToken, defaults.bool(forKey: "deviceRegistered") else {
            return .notRegistered
        }
        do {
            try await api.sendFeedback(FeedbackMark(token: token, alertId: alert.id, expected: expected))
        } catch {
            logger.error("feedback failed: \(error)")
            return .failed
        }
        marks[alert.id] = expected
        storeMarks()
        return .done
    }

    func unmark(_ alert: ThreatAlert) async -> MarkOutcome {
        guard let token = deviceToken else { return .notRegistered }
        do {
            try await api.withdrawFeedback(alertId: alert.id, token: token)
        } catch APIError.status(409) {
            return .underReview
        } catch APIError.status(404) {
            // already gone on the server: forget it here too
        } catch {
            logger.error("feedback withdraw failed: \(error)")
            return .failed
        }
        marks[alert.id] = nil
        storeMarks()
        return .done
    }

    @ObservationIgnored private var previewID: String?

    @discardableResult
    func previewSound(_ file: String) async -> Bool {
        guard criticalAlertsEnabled else { return false }
        let center = UNUserNotificationCenter.current()
        if let previewID {
            center.removePendingNotificationRequests(withIdentifiers: [previewID])
            center.removeDeliveredNotifications(withIdentifiers: [previewID])
        }
        let content = UNMutableNotificationContent()
        content.title = "Air Danger"
        content.sound = UNNotificationSound.criticalSoundNamed(
            UNNotificationSoundName(file),
            withAudioVolume: Float(criticalVolume)
        )
        content.interruptionLevel = .critical
        content.userInfo = ["test": true, "preview": true]
        let id = "sound-preview-\(UUID().uuidString)"
        previewID = id
        let request = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        do {
            try await center.add(request)
            return true
        } catch {
            logger.error("sound preview failed: \(error)")
            return false
        }
    }

    func sendTestNotification() async {
        let center = UNUserNotificationCenter.current()
        if await center.notificationSettings().authorizationStatus == .notDetermined {
            await requestAuthorization()
        }
        let content = UNMutableNotificationContent()
        content.title = tr("Тестове сповіщення")
        if criticalAlertsEnabled {
            content.body = tr("Так виглядатиме сповіщення про підтверджений пуск — воно лунає навіть у беззвучному режимі та в «Не турбувати».")
            content.sound = UNNotificationSound.criticalSoundNamed(
                UNNotificationSoundName(alertSound),
                withAudioVolume: Float(criticalVolume)
            )
            content.interruptionLevel = .critical
        } else {
            content.body = tr("Так виглядатиме сповіщення про підтверджений пуск — зі звуком на рівні гучності дзвінка.")
            content.sound = UNNotificationSound(named: UNNotificationSoundName(alertSound))
            content.interruptionLevel = .timeSensitive
        }
        content.userInfo = ["test": true]
        let request = UNNotificationRequest(
            identifier: "test-notification", content: content, trigger: nil
        )
        do {
            try await center.add(request)
        } catch {
            logger.error("test notification failed: \(error)")
        }
        #if DEBUG
        startSampleActivity()
        #endif
    }

    func endStaleActivities() async {
        let cutoff = Date().timeIntervalSince1970 - 1800
        for activity in Activity<ThreatActivityAttributes>.activities {
            guard activity.activityState == .active else { continue }
            let state = activity.content.state
            guard state.state == "active",
                  (state.lastAt ?? state.startedAt) < cutoff else { continue }
            await activity.end(activity.content, dismissalPolicy: .immediate)
        }
    }

    #if DEBUG
    private func startSampleActivity() {
        let now = Date().timeIntervalSince1970
        let state = ThreatActivityAttributes.ContentState(
            state: "active", type: "ballistic", severity: "inbound",
            text: "2х КР Циркон вектор Конотоп далі Київщина",
            count: 3, startedAt: now - 132, escalatedAt: now - 41, lastAt: nil
        )
        do {
            _ = try Activity<ThreatActivityAttributes>.request(
                attributes: ThreatActivityAttributes(episode: 0),
                content: .init(state: state, staleDate: nil)
            )
        } catch {
            logger.error("sample activity failed: \(error)")
        }
    }
    #endif

    func enableNotifications() async {
        await requestAuthorization()
        UIApplication.shared.registerForRemoteNotifications()
    }

    private func requestAuthorization() async {
        let center = UNUserNotificationCenter.current()
        do {
            _ = try await center.requestAuthorization(
                options: [.alert, .sound, .badge, .criticalAlert]
            )
        } catch {
            logger.error("critical alert authorization failed: \(error)")
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        }
        await refreshNotificationStatus()
    }

    func refreshNotificationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationsEnabled = settings.authorizationStatus == .authorized
            || settings.authorizationStatus == .provisional
        let critical = settings.criticalAlertSetting == .enabled
        guard critical != criticalAlertsEnabled else { return }
        criticalAlertsEnabled = critical
        defaults.set(true, forKey: "prefsDirty")
        logger.info("critical alerts \(critical ? "granted" : "revoked")")
        await syncPrefs()
    }

    func handleDeviceToken(_ tokenData: Data) async {
        let token = tokenData.hexString
        deviceToken = token
        do {
            try await api.register(registrationBody(token: token))
            defaults.set(true, forKey: "deviceRegistered")
            defaults.set(false, forKey: "prefsDirty")
            logger.info("device registered")
        } catch let error as APIError {
            defaults.set(false, forKey: "deviceRegistered")
            logger.error("device registration rejected: \(String(describing: error))")
        } catch {
            logger.error("device registration failed: \(error)")
            await syncPrefs()
        }
    }

    func registrationBody(token: String) -> DeviceRegistration {
        DeviceRegistration(
            token: token,
            warnings: warningsEnabled,
            sound: alertSound,
            critical: criticalAlertsEnabled,
            criticalVolume: criticalVolume,
            laStartToken: defaults.string(forKey: "laStartToken"),
            laUpdateToken: defaults.string(forKey: "laUpdateToken"),
            model: DeviceInfo.model,
            iosVersion: DeviceInfo.iosVersion
        )
    }
}
