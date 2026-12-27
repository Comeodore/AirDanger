import Foundation
import Observation
import os
import UIKit
import UserNotifications

enum AlertsFeed: Equatable {
    case loading
    case loaded([ThreatAlert])
    case unavailable

    var alerts: [ThreatAlert] {
        if case .loaded(let alerts) = self { alerts } else { [] }
    }
}

enum DeviceRegistrationState: Equatable {
    case unknown
    case registered
    case failed
}

enum TestNotificationOutcome: Equatable {
    case sent
    case denied
    case failed
}

@Observable
final class AppModel {
    static let shared: AppModel = {
        #if DEBUG
        if let fixtures = DebugFixtures.current { return fixtures.makeModel() }
        #endif
        return AppModel(cache: FeedCache())
    }()

    static let minCriticalVolume = 0.0
    static let maxCriticalVolume = 1.0

    private static let defaultCriticalVolume = maxCriticalVolume

    private static let alertsPage = 50
    private static let refreshInterval: TimeInterval = 30
    private static let pushFollowUpDelays: [Duration] = [.seconds(3), .seconds(5)]
    private static let feedLifetime = refreshInterval * 3

    private let api: any ThreatAPI
    private let notifications: any NotificationService
    private let defaults: UserDefaults
    private let cache: FeedCache?
    private let backgroundTime: any BackgroundTime
    private let pause: (Duration) async throws -> Void
    private let logger = Logger(subsystem: "comeodore.airdanger", category: "app")

    init(
        api: any ThreatAPI = APIClient(),
        notifications: any NotificationService = SystemNotificationService(),
        defaults: UserDefaults = .standard,
        cache: FeedCache?,
        backgroundTime: any BackgroundTime = SystemBackgroundTime(),
        pause: @escaping (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.api = api
        self.notifications = notifications
        self.defaults = defaults
        self.cache = cache
        self.backgroundTime = backgroundTime
        self.pause = pause

        onboarded = defaults.bool(forKey: "onboarded")
        isMuted = defaults.bool(forKey: "muted")
        warningsEnabled = defaults.object(forKey: "warningsEnabled") as? Bool ?? true
        let storedSound = defaults.string(forKey: "alertSound") ?? AlertSound.defaultFile
        alertSound = AlertSound.choices.contains { $0.file == storedSound }
            ? storedSound : AlertSound.defaultFile
        theme = AppTheme(rawValue: defaults.string(forKey: "theme") ?? "") ?? .system
        criticalVolume = Self.storedCriticalVolume(in: defaults)
        if defaults.bool(forKey: "criticalAlertsEnabled") {
            notificationAccess = .full
        } else {
            let allowed = defaults.object(forKey: "notificationsEnabled") as? Bool ?? true
            notificationAccess = allowed ? .withoutCritical : .denied
        }
        registrationState = defaults.bool(forKey: "deviceRegistered") ? .registered : .unknown
        if let snapshot = cache?.load() {
            alertsFeed = .loaded(snapshot.alerts)
            lastRefresh = snapshot.refreshedAt
        }
        loadMarks()
    }

    func runForegroundSession() async {
        async let deviceSync: Void = keepDeviceInSync()
        while !Task.isCancelled {
            await refreshAlerts()
            try? await pause(.seconds(Self.refreshInterval))
        }
        await deviceSync
    }

    private func keepDeviceInSync() async {
        await updateDeviceState()
        while !Task.isCancelled {
            // No cancellation check: leaving the app cuts the pause short, and what is unsent gets one more try.
            try? await pause(.seconds(Self.refreshInterval))
            if !deviceRegistered, !isSyncingDevice {
                registerForPushes()
            }
            await syncDevice()
        }
    }

    private func updateDeviceState() async {
        await endUnwantedActivities()
        #if DEBUG
        await DebugFixtures.current?.startActivityOnce()
        if SampleActivity.consumeSimulatorTap() { showThreats() }
        #endif
        await refreshNotificationStatus()
        await syncDevice()
        if registrationState == .failed {
            registerForPushes()
        }
    }

    private(set) var onboarded: Bool {
        didSet { defaults.set(onboarded, forKey: "onboarded") }
    }

    func completeOnboarding() {
        onboarded = true
    }

    enum Tab: Hashable {
        case threats
        case settings
    }

    var selectedTab = Tab.threats

    func showThreats() {
        selectedTab = .threats
    }

    func handleDeepLink(_ url: URL) {
        guard url.scheme == "airdanger", url.host() == "threats" else { return }
        showThreats()
    }

    var theme: AppTheme {
        didSet { defaults.set(theme.rawValue, forKey: "theme") }
    }

    private(set) var warningsEnabled: Bool {
        didSet { defaults.set(warningsEnabled, forKey: "warningsEnabled") }
    }

    private(set) var alertSound: String {
        didSet { defaults.set(alertSound, forKey: "alertSound") }
    }

    var criticalVolume: Double

    private(set) var isMuted: Bool {
        didSet { defaults.set(isMuted, forKey: "muted") }
    }

    func setMuted(_ muted: Bool) async {
        isMuted = muted
        // Before the request: this must work without a connection too.
        await endUnwantedActivities()
        await syncChangedPrefs()
    }

    func setWarnings(_ enabled: Bool) async {
        warningsEnabled = enabled
        await syncChangedPrefs()
    }

    func setSound(_ file: String) async {
        alertSound = file
        await syncChangedPrefs()
    }

    func commitCriticalVolume() async {
        guard criticalVolume != Self.storedCriticalVolume(in: defaults) else { return }
        defaults.set(criticalVolume, forKey: "criticalVolume")
        await syncChangedPrefs()
    }

    private static func storedCriticalVolume(in defaults: UserDefaults) -> Double {
        let stored = defaults.object(forKey: "criticalVolume") as? Double ?? defaultCriticalVolume
        return min(maxCriticalVolume, max(minCriticalVolume, stored))
    }

    func storeLiveActivityToken(_ token: String, key: String) async {
        guard defaults.string(forKey: key) != token else { return }
        defaults.set(token, forKey: key)
        logger.info("live activity token updated: \(key)")
        await syncChangedPrefs()
    }

    private func syncChangedPrefs() async {
        prefsDirty = true
        await syncDevice()
    }

    private var devicePrefs: DevicePrefs {
        DevicePrefs(
            muted: isMuted,
            warnings: warningsEnabled,
            sound: alertSound,
            critical: criticalAlertsEnabled,
            criticalVolume: Self.storedCriticalVolume(in: defaults),
            laStartToken: defaults.string(forKey: "laStartToken"),
            laUpdateToken: defaults.string(forKey: "laUpdateToken")
        )
    }

    private(set) var registrationState: DeviceRegistrationState
    private(set) var isRegistering = false

    private var deviceToken: String? {
        get { defaults.string(forKey: "deviceToken") }
        set { defaults.set(newValue, forKey: "deviceToken") }
    }

    private var deviceRegistered: Bool {
        get { defaults.bool(forKey: "deviceRegistered") }
        set { defaults.set(newValue, forKey: "deviceRegistered") }
    }

    private var prefsDirty: Bool {
        get { defaults.bool(forKey: "prefsDirty") }
        set { defaults.set(newValue, forKey: "prefsDirty") }
    }

    @ObservationIgnored private var isRegistrationDue = false
    @ObservationIgnored private var isSyncingDevice = false

    func registerForPushes() {
        isRegistering = true
        notifications.registerForPushes()
    }

    func handleDeviceToken(_ tokenData: Data) async {
        let token = tokenData.hexString
        if token != deviceToken {
            deviceToken = token
            deviceRegistered = false
        }
        isRegistrationDue = true
        await syncDevice()
    }

    func handlePushRegistrationFailure() {
        registrationState = deviceRegistered ? .registered : .failed
        isRegistering = isRegistrationDue
    }

    private enum DeviceRequest {
        case register(token: String)
        case update(token: String)
    }

    private var nextDeviceRequest: DeviceRequest? {
        guard let deviceToken else { return nil }
        if isRegistrationDue { return .register(token: deviceToken) }
        return prefsDirty && deviceRegistered ? .update(token: deviceToken) : nil
    }

    private func syncDevice() async {
        guard !isSyncingDevice, nextDeviceRequest != nil else { return }
        isSyncingDevice = true
        // A task of its own: the request must outlive the foreground session, which ends with the screen.
        await Task {
            await backgroundTime.run {
                defer { isSyncingDevice = false }
                while let request = nextDeviceRequest {
                    guard await send(request) else { return }
                }
            }
        }.value
    }

    private func send(_ request: DeviceRequest) async -> Bool {
        switch request {
        case .register(let token): await register(token: token)
        case .update(let token): await updatePrefs(token: token)
        }
    }

    private func register(token: String) async -> Bool {
        isRegistrationDue = false
        defer { isRegistering = isRegistrationDue }
        let sentPrefs = devicePrefs
        // The server may apply the request even when its answer never arrives.
        prefsDirty = true
        do {
            try await api.register(registrationBody(token: token))
            guard token == deviceToken else { return true }
            deviceRegistered = true
            prefsDirty = devicePrefs != sentPrefs
            registrationState = .registered
            logger.info("device registered")
            return true
        } catch {
            logger.error("device registration failed: \(error)")
            guard token == deviceToken else { return true }
            if (error as? APIError)?.isRejection == true {
                deviceRegistered = false
            }
            isRegistrationDue = false
            registrationState = deviceRegistered ? .registered : .failed
            return false
        }
    }

    private func updatePrefs(token: String) async -> Bool {
        let prefs = devicePrefs
        do {
            try await api.updateDevice(prefs, token: token)
            guard token == deviceToken else { return true }
            prefsDirty = devicePrefs != prefs
            registrationState = .registered
            logger.info("device prefs synced")
            return true
        } catch APIError.status(404) {
            guard token == deviceToken else { return true }
            logger.warning("prefs sync got 404, re-registering device")
            deviceRegistered = false
            registrationState = .unknown
            registerForPushes()
            return true
        } catch {
            logger.error("prefs sync failed: \(error)")
            return false
        }
    }

    func registrationBody(token: String) -> DeviceRegistration {
        let prefs = devicePrefs
        return DeviceRegistration(
            token: token,
            muted: prefs.muted,
            warnings: prefs.warnings,
            sound: prefs.sound,
            critical: prefs.critical,
            criticalVolume: prefs.criticalVolume,
            laStartToken: prefs.laStartToken,
            laUpdateToken: prefs.laUpdateToken,
            model: DeviceInfo.model,
            iosVersion: DeviceInfo.iosVersion
        )
    }

    private(set) var alertsFeed: AlertsFeed = .loading
    var isRefreshing: Bool { runningRefreshes > 0 }
    private var runningRefreshes = 0
    @ObservationIgnored private var startedRefreshes = 0
    @ObservationIgnored private var appliedRefresh = 0
    @ObservationIgnored private var pushFollowUp: Task<Void, Never>?
    private(set) var lastRefresh: Date?
    private(set) var lastRefreshFailed = false

    private(set) var alertsExhausted = false
    private(set) var loadMoreFailed = false
    @ObservationIgnored private var isLoadingMore = false

    func threatStatus(at now: Date = .now) -> ThreatStatus {
        ThreatStatus(alerts: alertsFeed.alerts, now: now)
    }

    func isFeedStale(at now: Date = .now) -> Bool {
        if lastRefreshFailed { return true }
        guard let lastRefresh else { return false }
        return now.timeIntervalSince(lastRefresh) > Self.feedLifetime
    }

    func refreshAlerts() async {
        startedRefreshes += 1
        let number = startedRefreshes
        runningRefreshes += 1
        defer { runningRefreshes -= 1 }
        do {
            let page = try await api.alerts(limit: Self.alertsPage, before: nil)
            guard number > appliedRefresh else { return }
            appliedRefresh = number
            show(firstPage: page)
            let now = Date.now
            lastRefresh = now
            lastRefreshFailed = false
            store(FeedCache.Snapshot(refreshedAt: now, alerts: page))
        } catch let error where Self.isCancellation(error) {
            // The screen went away, which says nothing about the connection.
        } catch {
            logger.error("alerts refresh failed: \(error)")
            guard number > appliedRefresh else { return }
            lastRefreshFailed = true
            if alertsFeed == .loading {
                alertsFeed = .unavailable
            }
        }
    }

    @discardableResult
    func refreshAfterPush(of alertDate: Date?) -> Task<Void, Never> {
        pushFollowUp?.cancel()
        let followUp = Task {
            await refreshAlerts()
            for delay in Self.pushFollowUpDelays {
                if let alertDate, let newest = alertsFeed.alerts.first, newest.ts >= alertDate { return }
                do { try await pause(delay) } catch { return }
                await refreshAlerts()
            }
        }
        pushFollowUp = followUp
        return followUp
    }

    private func show(firstPage page: [ThreatAlert]) {
        let existing = alertsFeed.alerts
        let ids = Set(page.map(\.id))
        let isWholeFeed = page.count < Self.alertsPage
        // A page that shares nothing with the loaded rows leaves a hole between them.
        let continuesExisting = existing.contains { ids.contains($0.id) }
        if continuesExisting, !isWholeFeed {
            alertsFeed = .loaded(Self.merged(fresh: page, over: existing))
        } else {
            alertsFeed = .loaded(page)
            alertsExhausted = isWholeFeed
            loadMoreFailed = false
        }
    }

    private func store(_ snapshot: FeedCache.Snapshot) {
        do {
            try cache?.save(snapshot)
        } catch {
            logger.error("feed cache write failed: \(error)")
        }
    }

    func loadMoreAlerts() async {
        guard !isLoadingMore else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        // Repeats if a refresh replaced the rows meanwhile: the new last row needs a page of its own.
        while let last = alertsFeed.alerts.last, !alertsExhausted {
            loadMoreFailed = false
            do {
                let page = try await api.alerts(limit: Self.alertsPage, before: last.id)
                guard alertsFeed.alerts.last?.id == last.id else { continue }
                alertsExhausted = page.count < Self.alertsPage
                alertsFeed = .loaded(Self.appended(page, to: alertsFeed.alerts))
            } catch {
                logger.error("alerts page failed: \(error)")
                guard alertsFeed.alerts.last?.id == last.id else { continue }
                loadMoreFailed = true
            }
            return
        }
    }

    static func merged(fresh page: [ThreatAlert], over existing: [ThreatAlert]) -> [ThreatAlert] {
        guard let oldest = page.last else { return page }
        let ids = Set(page.map(\.id))
        return page + existing.filter { !ids.contains($0.id) && $0.isOlder(than: oldest) }
    }

    static func appended(_ page: [ThreatAlert], to current: [ThreatAlert]) -> [ThreatAlert] {
        let ids = Set(current.map(\.id))
        return current + page.filter { !ids.contains($0.id) }
    }

    private static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || (error as? URLError)?.code == .cancelled
    }

    func openPost(of alert: ThreatAlert) {
        if let post = alert.msgId {
            open(web: AppConfig.postURL(alert.channel, post: post),
                 app: AppConfig.postDeepLink(alert.channel, post: post))
        } else {
            open(web: AppConfig.channelURL(alert.channel),
                 app: AppConfig.channelDeepLink(alert.channel))
        }
    }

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

    enum MarkOutcome {
        case done
        case notRegistered
        case underReview
        case failed
        case inProgress
    }

    private(set) var marks: [Int: Verdict] = [:]
    private(set) var pendingMarks: Set<Int> = []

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

    func mark(_ alert: ThreatAlert, as expected: Verdict) async -> MarkOutcome {
        guard let token = deviceToken, deviceRegistered else { return .notRegistered }
        guard pendingMarks.insert(alert.id).inserted else { return .inProgress }
        defer { pendingMarks.remove(alert.id) }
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
        guard pendingMarks.insert(alert.id).inserted else { return .inProgress }
        defer { pendingMarks.remove(alert.id) }
        do {
            try await api.withdrawFeedback(alertId: alert.id, token: token)
        } catch APIError.status(409) {
            return .underReview
        } catch APIError.status(404) {
            // Already gone on the server: forget it here too.
        } catch {
            logger.error("feedback withdraw failed: \(error)")
            return .failed
        }
        marks[alert.id] = nil
        storeMarks()
        return .done
    }

    private(set) var notificationAccess: NotificationAccess {
        didSet {
            defaults.set(notificationsEnabled, forKey: "notificationsEnabled")
            defaults.set(criticalAlertsEnabled, forKey: "criticalAlertsEnabled")
        }
    }

    var notificationsEnabled: Bool { notificationAccess.isAuthorized }

    var criticalAlertsEnabled: Bool { notificationAccess == .full }

    @discardableResult
    func requestNotificationAccess() async -> NotificationAccess {
        await apply(notifications.requestAccess())
        return notificationAccess
    }

    func refreshNotificationStatus() async {
        await apply(notifications.access())
    }

    private func apply(_ access: NotificationAccess) async {
        let hadCritical = criticalAlertsEnabled
        notificationAccess = access
        guard criticalAlertsEnabled != hadCritical else { return }
        logger.info("critical alerts \(self.criticalAlertsEnabled ? "granted" : "revoked")")
        await syncChangedPrefs()
    }

    func sendTestNotification() async -> TestNotificationOutcome {
        await refreshNotificationStatus()
        if notificationAccess == .undetermined {
            await requestNotificationAccess()
        }
        guard notificationsEnabled else { return .denied }
        #if DEBUG
        SampleActivity.start(.launch)
        #endif
        guard let deviceToken else { return .failed }
        do {
            try await api.sendTestPush(token: deviceToken)
            return .sent
        } catch {
            logger.error("test push failed: \(error)")
            return .failed
        }
    }

    private func criticalSound(_ file: String) -> UNNotificationSound {
        .criticalSoundNamed(UNNotificationSoundName(file), withAudioVolume: Float(criticalVolume))
    }

    private let soundPreview = SoundPreview()
    @ObservationIgnored private var previewID: String?

    func previewSound(_ file: String) async {
        stopSoundPreview()
        guard criticalAlertsEnabled else {
            soundPreview.play(file)
            return
        }
        let content = UNMutableNotificationContent()
        content.title = "Air Danger"
        content.sound = criticalSound(file)
        content.interruptionLevel = .critical
        content.userInfo = ["test": true, "preview": true]
        let id = "sound-preview-\(UUID().uuidString)"
        previewID = id
        do {
            try await notifications.deliver(content, id: id)
        } catch {
            logger.error("sound preview failed: \(error)")
            soundPreview.play(file)
        }
    }

    func stopSoundPreview() {
        soundPreview.stop()
        if let previewID {
            notifications.withdraw(id: previewID)
        }
        previewID = nil
    }
}
