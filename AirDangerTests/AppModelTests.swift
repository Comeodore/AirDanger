import UserNotifications
import XCTest
@testable import AirDanger

private final class StubAPI: ThreatAPI {
    var pages: [Result<[ThreatAlert], Error>] = []
    var registerError: Error?
    var updateError: Error?
    var testPushError: Error?
    private(set) var registrations: [DeviceRegistration] = []
    private(set) var updates: [DevicePrefs] = []
    private(set) var requestedPages: [Int?] = []
    private(set) var testPushes: [String] = []
    private(set) var feedback = 0
    var onAlerts: () async -> Void = {}
    var onFeedback: () async -> Void = {}
    var onRegister: () async -> Void = {}
    var onUpdate: () async -> Void = {}

    func alerts(limit: Int, before: Int?) async throws -> [ThreatAlert] {
        requestedPages.append(before)
        guard !pages.isEmpty else { throw URLError(.cancelled) }
        let page = pages.removeFirst()
        await onAlerts()
        return try page.get()
    }

    func register(_ registration: DeviceRegistration) async throws {
        registrations.append(registration)
        await onRegister()
        if let registerError { throw registerError }
    }

    func updateDevice(_ prefs: DevicePrefs, token: String) async throws {
        updates.append(prefs)
        await onUpdate()
        if let updateError { throw updateError }
    }

    func sendTestPush(token: String) async throws {
        testPushes.append(token)
        if let testPushError { throw testPushError }
    }

    func sendFeedback(_ mark: FeedbackMark) async throws {
        feedback += 1
        await onFeedback()
    }

    func withdrawFeedback(alertId: Int, token: String) async throws {}
}

private final class StubNotifications: NotificationService {
    var current = NotificationAccess.undetermined
    var answer = NotificationAccess.full
    private(set) var pushRegistrations = 0
    var onRegisterForPushes: () -> Void = {}

    func access() async -> NotificationAccess { current }

    func requestAccess() async -> NotificationAccess {
        current = answer
        return answer
    }

    func registerForPushes() {
        pushRegistrations += 1
        onRegisterForPushes()
    }

    func deliver(_ content: UNNotificationContent, id: String) async throws {}

    func withdraw(id: String) {}
}

private final class StubBackgroundTime: BackgroundTime {
    private(set) var isRunning = false

    func run(_ work: @MainActor () async -> Void) async {
        isRunning = true
        await work()
        isRunning = false
    }
}

final class AppModelTests: XCTestCase {
    private let suite = "AppModelTests"
    private let token = Data([0xAB, 0x01])
    private var defaults: UserDefaults!
    private var cache: FeedCache!
    private var api: StubAPI!
    private var notifications: StubNotifications!
    private var backgroundTime: StubBackgroundTime!

    override func setUp() async throws {
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
        cache = FeedCache(url: .temporaryDirectory.appending(path: "\(UUID().uuidString).json"))
        api = StubAPI()
        notifications = StubNotifications()
        backgroundTime = StubBackgroundTime()
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: cache.url)
    }

    private func makeModel(pause: @escaping (Duration) async throws -> Void = { _ in }) -> AppModel {
        AppModel(
            api: api, notifications: notifications, defaults: defaults, cache: cache,
            backgroundTime: backgroundTime, pause: pause
        )
    }

    private func page(newest: Int, count: Int) -> [ThreatAlert] {
        (0..<count).map { index in
            ThreatAlert(id: newest - index, ts: Date(timeIntervalSince1970: Double(newest - index) * 60),
                        channel: "kpszsu", type: "ballistic", severity: "warning", text: "")
        }
    }

    func testRefreshFailureKeepsTheRowsAndMarksTheFeedStale() async {
        let rows = page(newest: 3, count: 3)
        api.pages = [.success(rows), .failure(URLError(.timedOut)), .success(rows)]
        let model = makeModel()
        await model.refreshAlerts()
        XCTAssertFalse(model.isFeedStale())
        let refreshed = model.lastRefresh

        await model.refreshAlerts()
        XCTAssertEqual(model.alertsFeed, .loaded(rows))
        XCTAssertTrue(model.isFeedStale())
        XCTAssertEqual(model.lastRefresh, refreshed)

        await model.refreshAlerts()
        XCTAssertFalse(model.isFeedStale())
    }

    func testFeedGoesStaleWithTime() async throws {
        api.pages = [.success([])]
        let model = makeModel()
        await model.refreshAlerts()
        let refreshed = try XCTUnwrap(model.lastRefresh)
        XCTAssertFalse(model.isFeedStale(at: refreshed.addingTimeInterval(90)))
        XCTAssertTrue(model.isFeedStale(at: refreshed.addingTimeInterval(91)))
    }

    func testFirstLoadFailureIsUnavailableButCancellationIsNot() async {
        api.pages = [.failure(URLError(.cancelled)), .failure(URLError(.timedOut))]
        let model = makeModel()
        await model.refreshAlerts()
        XCTAssertEqual(model.alertsFeed, .loading)
        XCTAssertFalse(model.lastRefreshFailed)
        await model.refreshAlerts()
        XCTAssertEqual(model.alertsFeed, .unavailable)
    }

    func testColdStartShowsTheCachedFeed() async {
        let rows = page(newest: 3, count: 3)
        api.pages = [.success(rows)]
        let first = makeModel()
        await first.refreshAlerts()

        let second = makeModel()
        XCTAssertEqual(second.alertsFeed, .loaded(rows))
        XCTAssertEqual(second.lastRefresh, first.lastRefresh)
    }

    func testBrokenCacheIsIgnored() async throws {
        try Data("{".utf8).write(to: cache.url)
        let model = makeModel()
        XCTAssertEqual(model.alertsFeed, .loading)
        XCTAssertNil(model.lastRefresh)
    }

    func testAPageThatSharesNoRowsReplacesTheFeedAndItsPaging() async {
        let fresh = page(newest: 200, count: 50)
        api.pages = [.success(page(newest: 60, count: 50)), .failure(URLError(.timedOut)), .success(fresh)]
        let model = makeModel()
        await model.refreshAlerts()
        await model.loadMoreAlerts()
        XCTAssertTrue(model.loadMoreFailed)
        await model.refreshAlerts()
        XCTAssertEqual(model.alertsFeed, .loaded(fresh))
        XCTAssertFalse(model.alertsExhausted)
        XCTAssertFalse(model.loadMoreFailed)
    }

    func testLoadMoreFailureCanBeRetried() async {
        api.pages = [.success(page(newest: 60, count: 50)), .failure(URLError(.timedOut)),
                     .success(page(newest: 10, count: 10))]
        let model = makeModel()
        await model.refreshAlerts()
        await model.loadMoreAlerts()
        XCTAssertTrue(model.loadMoreFailed)
        await model.loadMoreAlerts()
        XCTAssertFalse(model.loadMoreFailed)
        XCTAssertTrue(model.alertsExhausted)
        XCTAssertEqual(model.alertsFeed.alerts.count, 60)
    }

    func testARefreshThatEndsAfterANewerOneChangesNothing() async {
        let newer = page(newest: 4, count: 4)
        let lateResults: [Result<[ThreatAlert], Error>] = [
            .success(page(newest: 3, count: 3)), .failure(URLError(.timedOut)),
        ]
        for late in lateResults {
            api.pages = [late, .success(newer)]
            let model = makeModel()
            api.onAlerts = { [api] in
                api?.onAlerts = {}
                await model.refreshAlerts()
                XCTAssertTrue(model.isRefreshing, "the first one still runs")
            }
            await model.refreshAlerts()
            XCTAssertFalse(model.isRefreshing)
            XCTAssertFalse(model.lastRefreshFailed)
            XCTAssertEqual(model.alertsFeed, .loaded(newer))
            XCTAssertEqual(cache.load()?.alerts, newer)
        }
    }

    func testAnOlderRefreshStillCountsWhenTheNewerOneFailed() async {
        let rows = page(newest: 3, count: 3)
        api.pages = [.success(rows), .failure(URLError(.timedOut))]
        let model = makeModel()
        api.onAlerts = { [api] in
            api?.onAlerts = {}
            await model.refreshAlerts()
        }
        await model.refreshAlerts()
        XCTAssertEqual(model.alertsFeed, .loaded(rows))
        XCTAssertFalse(model.lastRefreshFailed)
    }

    func testAPageOfReplacedRowsIsLoadedAgainForTheNewOnes() async {
        let discarded: [Result<[ThreatAlert], Error>] = [
            .success(page(newest: 10, count: 10)), .failure(URLError(.timedOut)),
        ]
        for old in discarded {
            try? FileManager.default.removeItem(at: cache.url)
            api.pages = [.success(page(newest: 60, count: 50)), old,
                         .success(page(newest: 200, count: 50)), .success(page(newest: 150, count: 10))]
            let model = makeModel()
            await model.refreshAlerts()
            api.onAlerts = { [api] in
                api?.onAlerts = {}
                await model.refreshAlerts()
            }
            await model.loadMoreAlerts()
            XCTAssertEqual(api.requestedPages.suffix(4), [nil, 11, nil, 151])
            XCTAssertEqual(model.alertsFeed, .loaded(page(newest: 200, count: 60)))
            XCTAssertTrue(model.alertsExhausted)
            XCTAssertFalse(model.loadMoreFailed)
        }
    }

    func testAPushRefreshesUntilItsAlertIsInTheFeed() async {
        let old = page(newest: 3, count: 3)
        let new = page(newest: 4, count: 4)
        var pauses: [Duration] = []
        let model = makeModel { pauses.append($0) }

        api.pages = [.success(old), .success(new)]
        await model.refreshAfterPush(of: new[0].ts).value
        XCTAssertEqual(pauses, [.seconds(3)])
        XCTAssertEqual(model.alertsFeed, .loaded(new))

        pauses = []
        api.pages = [.success(new)]
        await model.refreshAfterPush(of: new[0].ts).value
        XCTAssertEqual(pauses, [], "the alert is there at once")

        api.pages = [.success(new), .success(new), .success(new)]
        await model.refreshAfterPush(of: nil).value
        XCTAssertEqual(pauses, [.seconds(3), .seconds(5)])
    }

    func testANewerPushTakesOverTheRefreshes() async {
        let rows = page(newest: 3, count: 3)
        var newerPush: () -> Void = {}
        var second: Task<Void, Never>?
        let model = makeModel { _ in
            newerPush()
            try Task.checkCancellation()
        }
        newerPush = { second = model.refreshAfterPush(of: rows[0].ts) }
        api.pages = [.success([]), .success(rows)]
        await model.refreshAfterPush(of: rows[0].ts).value
        await second?.value
        XCTAssertEqual(api.requestedPages.count, 2)
        XCTAssertEqual(model.alertsFeed, .loaded(rows))
    }

    func testAPushDateIsReadAsTheServerWritesIt() {
        let whole = Date(timeIntervalSince1970: 1_765_018_800)
        XCTAssertEqual(APIClient.date(from: "2025-12-06T13:00:00+02:00"), whole)
        XCTAssertEqual(APIClient.date(from: "2025-12-06T13:00:00.500000+02:00"), whole.addingTimeInterval(0.5))
        XCTAssertNil(APIClient.date(from: "yesterday"))
    }

    func testOnboardingIsStoredUnderTheExistingKey() async {
        let model = makeModel()
        XCTAssertFalse(model.onboarded)
        model.completeOnboarding()
        XCTAssertTrue(defaults.bool(forKey: "onboarded"))
        XCTAssertTrue(makeModel().onboarded)
    }

    func testOnlyTheThreatsLinkRequestsTheThreatsScreen() async throws {
        let model = makeModel()
        model.selectedTab = .settings
        model.handleDeepLink(try XCTUnwrap(URL(string: "airdanger://settings")))
        XCTAssertEqual(model.selectedTab, .settings)
        model.handleDeepLink(try XCTUnwrap(URL(string: "airdanger://threats")))
        XCTAssertEqual(model.selectedTab, .threats)
    }

    func testUnknownDeviceIsRegisteredAgain() async {
        let model = makeModel()
        await model.handleDeviceToken(token)
        api.updateError = APIError.status(404)
        await model.setWarnings(false)
        XCTAssertEqual(model.registrationState, .unknown)
        XCTAssertEqual(notifications.pushRegistrations, 1)
        XCTAssertFalse(defaults.bool(forKey: "deviceRegistered"))
    }

    func testAFailedRegistrationIsRetriedWhileTheAppStaysOpen() async throws {
        api.registerError = URLError(.timedOut)
        // Past the retry that every return to the app makes.
        api.onRegister = { [api] in
            if api?.registrations.count == 4 { api?.registerError = nil }
        }
        let model = makeModel { _ in try await Task.sleep(for: .milliseconds(5)) }
        notifications.onRegisterForPushes = { [token] in
            Task { await model.handleDeviceToken(token) }
        }
        let session = Task { await model.runForegroundSession() }
        for _ in 0..<400 where model.registrationState != .registered {
            try await Task.sleep(for: .milliseconds(5))
        }
        session.cancel()
        await session.value
        XCTAssertEqual(model.registrationState, .registered)
        XCTAssertEqual(api.registrations.count, 4, "a registered device is not registered again")
    }

    func testTheFailureStandsUntilTheRetryIsAnswered() async {
        let model = makeModel()
        api.registerError = URLError(.timedOut)
        await model.handleDeviceToken(token)
        XCTAssertEqual(model.registrationState, .failed)
        XCTAssertFalse(model.isRegistering)

        model.registerForPushes()
        XCTAssertEqual(model.registrationState, .failed)
        XCTAssertTrue(model.isRegistering)
        await model.handleDeviceToken(token)
        XCTAssertEqual(model.registrationState, .failed)
        XCTAssertFalse(model.isRegistering)

        model.registerForPushes()
        model.handlePushRegistrationFailure()
        XCTAssertFalse(model.isRegistering)

        api.registerError = nil
        model.registerForPushes()
        await model.handleDeviceToken(token)
        XCTAssertEqual(model.registrationState, .registered)
        XCTAssertFalse(model.isRegistering)
    }

    func testOnlyARejectionForgetsAKnownDevice() async {
        let model = makeModel()
        await model.handleDeviceToken(token)
        let failures = [
            URLError(.timedOut), APIError.status(500), APIError.status(502), APIError.status(408), APIError.status(429),
        ] as [Error]
        for error in failures {
            api.registerError = error
            await model.handleDeviceToken(token)
            XCTAssertEqual(model.registrationState, .registered, "\(error)")
        }
        await model.setMuted(true)
        XCTAssertEqual(api.updates.map(\.muted), [true])

        api.registerError = APIError.status(400)
        await model.handleDeviceToken(token)
        XCTAssertEqual(model.registrationState, .failed)
        XCTAssertFalse(defaults.bool(forKey: "deviceRegistered"))
    }

    func testANewTokenIsUnknownToTheServerUntilItAnswers() async {
        await makeModel().handleDeviceToken(token)
        api.registerError = URLError(.timedOut)
        let model = makeModel()
        await model.handleDeviceToken(Data([0xCD]))
        XCTAssertEqual(model.registrationState, .failed, "the server does not know the new token")
        XCTAssertFalse(defaults.bool(forKey: "deviceRegistered"))

        let relaunched = makeModel()
        XCTAssertEqual(relaunched.registrationState, .unknown)
        await relaunched.handleDeviceToken(Data([0xCD]))
        XCTAssertEqual(relaunched.registrationState, .failed)
    }

    func testAnAnswerForAReplacedTokenSaysNothingAboutTheNewOne() async {
        let model = makeModel()
        api.onRegister = { [api] in
            api?.onRegister = { api?.registerError = URLError(.timedOut) }
            await model.handleDeviceToken(Data([0xCD]))
        }
        await model.handleDeviceToken(token)
        XCTAssertEqual(api.registrations.map(\.token), ["ab01", "cd"])
        XCTAssertEqual(model.registrationState, .failed)
        XCTAssertFalse(defaults.bool(forKey: "deviceRegistered"))
    }

    func testARegistrationWaitsForThePreferencesOnTheirWay() async {
        let model = makeModel()
        await model.handleDeviceToken(token)
        api.onUpdate = { [api, token] in
            await model.handleDeviceToken(token)
            XCTAssertEqual(api?.registrations.count, 1, "requests must not overlap")
        }
        await model.setMuted(true)
        XCTAssertEqual(api.registrations.map(\.muted), [false, true])
    }

    func testPreferencesOfAnUnansweredRegistrationAreSentAgain() async {
        let model = makeModel()
        await model.handleDeviceToken(token)
        XCTAssertFalse(defaults.bool(forKey: "prefsDirty"))
        api.registerError = URLError(.networkConnectionLost)
        await model.handleDeviceToken(token)
        XCTAssertTrue(defaults.bool(forKey: "prefsDirty"))
    }

    func testAChangeIsSentThoughItsScreenIsGone() async {
        let model = makeModel()
        await model.handleDeviceToken(token)
        var change: Task<Void, Never>?
        api.onUpdate = { [backgroundTime] in
            change?.cancel()
            XCTAssertFalse(Task.isCancelled)
            XCTAssertEqual(backgroundTime?.isRunning, true)
        }
        change = Task { await model.setMuted(true) }
        await change?.value
        XCTAssertFalse(defaults.bool(forKey: "prefsDirty"))
        XCTAssertFalse(backgroundTime.isRunning)
    }

    func testAChangeDuringAFailedSyncWaitsForTheNextOne() async {
        let model = makeModel()
        await model.handleDeviceToken(token)
        api.updateError = URLError(.notConnectedToInternet)
        api.onUpdate = { await model.setSound("pulse.caf") }
        await model.setMuted(true)
        XCTAssertEqual(api.updates.count, 1)
        XCTAssertTrue(defaults.bool(forKey: "prefsDirty"))
    }

    func testTheServerNeverSeesTheVolumeOfAnUnfinishedDrag() async {
        let model = makeModel()
        model.criticalVolume = 0.4
        await model.handleDeviceToken(token)
        await model.setWarnings(false)
        XCTAssertEqual(api.registrations.map(\.criticalVolume), [1])
        XCTAssertEqual(api.updates.map(\.criticalVolume), [1])
    }

    func testVolumeIsStoredOnlyOnCommit() async {
        let model = makeModel()
        await model.handleDeviceToken(token)
        model.criticalVolume = 0.4
        XCTAssertNil(defaults.object(forKey: "criticalVolume"))
        await model.commitCriticalVolume()
        XCTAssertEqual(defaults.double(forKey: "criticalVolume"), 0.4)
        XCTAssertEqual(api.updates.map(\.criticalVolume), [0.4])
        await model.commitCriticalVolume()
        XCTAssertEqual(api.updates.count, 1, "an unchanged volume is not sent again")
    }

    func testMutedIsStoredAndSentWithEveryRequest() async {
        let model = makeModel()
        XCTAssertFalse(model.isMuted)
        await model.handleDeviceToken(token)
        await model.setMuted(true)
        XCTAssertEqual(api.updates.map(\.muted), [true])

        let restored = makeModel()
        XCTAssertTrue(restored.isMuted)
        await restored.handleDeviceToken(token)
        XCTAssertEqual(api.registrations.map(\.muted), [false, true])

        await restored.setMuted(false)
        XCTAssertEqual(api.updates.map(\.muted), [true, false])
        XCTAssertFalse(makeModel().isMuted)
    }

    func testFailedMuteIsSentAgain() async throws {
        let model = makeModel { _ in try await Task.sleep(for: .milliseconds(5)) }
        await model.handleDeviceToken(token)
        api.updateError = URLError(.timedOut)
        await model.setMuted(true)
        XCTAssertTrue(model.isMuted)
        XCTAssertTrue(defaults.bool(forKey: "prefsDirty"))

        api.updateError = nil
        let session = Task { await model.runForegroundSession() }
        for _ in 0..<400 where defaults.bool(forKey: "prefsDirty") {
            try await Task.sleep(for: .milliseconds(5))
        }
        session.cancel()
        await session.value
        XCTAssertEqual(api.updates.map(\.muted), [true, true])
        XCTAssertFalse(defaults.bool(forKey: "prefsDirty"))
    }

    func testChangeDuringASyncGoesOutAfterIt() async {
        let model = makeModel()
        await model.handleDeviceToken(token)
        api.onUpdate = { [api] in
            api?.onUpdate = {}
            await model.setMuted(false)
            XCTAssertEqual(api?.updates.count, 1, "requests must not overlap")
        }
        await model.setMuted(true)
        XCTAssertEqual(api.updates.map(\.muted), [true, false])
        XCTAssertFalse(defaults.bool(forKey: "prefsDirty"))
    }

    func testChangeDuringRegistrationIsNotLost() async {
        let model = makeModel()
        api.onRegister = { [api] in
            await model.setMuted(true)
            XCTAssertEqual(api?.updates, [], "requests must not overlap")
        }
        await model.handleDeviceToken(token)
        XCTAssertEqual(api.registrations.map(\.muted), [false])
        XCTAssertEqual(api.updates.map(\.muted), [true])
    }

    func testRequestReportsTheAccessWithoutRegisteringForPushes() async {
        let model = makeModel()
        notifications.answer = .withoutCritical
        let access = await model.requestNotificationAccess()
        XCTAssertEqual(access, .withoutCritical)
        XCTAssertTrue(model.notificationsEnabled)
        XCTAssertFalse(model.criticalAlertsEnabled)
        XCTAssertEqual(notifications.pushRegistrations, 0)
    }

    func testTheTestPushIsAskedForWithTheCurrentToken() async {
        let model = makeModel()
        notifications.current = .full
        await model.handleDeviceToken(token)
        await model.handleDeviceToken(Data([0xCD]))
        let sent = await model.sendTestNotification()
        XCTAssertEqual(sent, .sent)
        XCTAssertEqual(api.testPushes, ["cd"])

        for error in [APIError.status(404), APIError.status(429), URLError(.timedOut)] as [Error] {
            api.testPushError = error
            let failed = await model.sendTestNotification()
            XCTAssertEqual(failed, .failed, "\(error)")
        }
        await SampleActivity.endAll()
    }

    func testTheTestPushNeedsPermissionAndAToken() async {
        let model = makeModel()
        notifications.current = .full
        let withoutToken = await model.sendTestNotification()
        XCTAssertEqual(withoutToken, .failed)

        await model.handleDeviceToken(token)
        notifications.current = .denied
        let denied = await model.sendTestNotification()
        XCTAssertEqual(denied, .denied)
        XCTAssertEqual(api.testPushes, [])
        await SampleActivity.endAll()
    }

    func testTheTextsOfTheTestPushAreInTheCatalog() throws {
        // TEST_TITLE_KEY, TEST_BODY_KEY_CRITICAL and TEST_BODY_KEY of the server's app/push.py.
        let keys = [
            "Тестове сповіщення",
            "Так виглядатиме сповіщення про підтверджений пуск — воно лунає навіть у беззвучному режимі та в «Не турбувати».",
            "Так виглядатиме сповіщення про підтверджений пуск — з гучністю дзвінка.",
        ]
        for language in ["uk", "en"] {
            let path = try XCTUnwrap(Bundle.main.path(forResource: language, ofType: "lproj"))
            let bundle = try XCTUnwrap(Bundle(path: path))
            for key in keys {
                let translation = bundle.localizedString(forKey: key, value: "missing", table: nil)
                XCTAssertNotEqual(translation, "missing", "\(language): \(key)")
            }
        }
    }

    func testMarkIsPendingWhileItIsSentAndNotSentTwice() async {
        let model = makeModel()
        let alert = page(newest: 7, count: 1)[0]
        let unregistered = await model.mark(alert, as: .nothing)
        XCTAssertEqual(unregistered, .notRegistered)

        await model.handleDeviceToken(token)
        api.onFeedback = {
            XCTAssertEqual(model.pendingMarks, [7])
            let second = await model.mark(alert, as: .clear)
            XCTAssertEqual(second, .inProgress)
        }
        let outcome = await model.mark(alert, as: .nothing)
        XCTAssertEqual(outcome, .done)
        XCTAssertEqual(api.feedback, 1)
        XCTAssertEqual(model.marks, [7: .nothing])
        XCTAssertEqual(model.pendingMarks, [])
        XCTAssertEqual(makeModel().marks, [7: .nothing])
    }
}

final class KyivTimeTests: XCTestCase {
    private func date(_ string: String) throws -> Date {
        try XCTUnwrap(ISO8601DateFormatter().date(from: string))
    }

    func testMomentNamesTheDayOnlyWhenItIsNotToday() throws {
        let now = try date("2026-12-25T10:00:00Z")
        let time = "14:10"
        let day = AppLanguage.current == .uk ? "12 грудня" : "12 December"
        XCTAssertEqual(KyivTime.moment(of: try date("2026-12-25T08:00:00Z"), now: now), "10:00")
        XCTAssertEqual(KyivTime.moment(of: try date("2026-12-24T12:10:00Z"), now: now), tr("вчора о \(time)"))
        XCTAssertEqual(KyivTime.moment(of: try date("2026-12-12T12:10:00Z"), now: now), tr("\(day) о \(time)"))
    }
}

final class DebugFixturesTests: XCTestCase {
    func testFixturesNeedAnArgument() {
        XCTAssertNil(DebugFixtures(arguments: ["AppleLanguages": "(uk)"]))
        XCTAssertEqual(DebugFixtures(arguments: ["fixture": "launch"])?.feed, .launch)
        XCTAssertEqual(DebugFixtures(arguments: ["fixtureNotifications": "denied"])?.feed, .quiet)
        XCTAssertEqual(DebugFixtures(arguments: ["fixtureMuted": "1"])?.startsMuted, true)
    }

    func testAMisspelledFixtureArgumentIsFound() {
        func unusable(_ arguments: String..., parsed: [String: Any] = [:]) -> String? {
            DebugFixtures.unusableArgument(in: arguments, parsed: parsed)
        }
        XCTAssertNil(unusable("app", "-AppleLanguages", "(uk)", parsed: ["AppleLanguages": ["uk"]]))
        XCTAssertNil(unusable("app", "-fixture", "launch", parsed: ["fixture": "launch"]))
        XCTAssertEqual(unusable("app", "-fixtures", "launch", parsed: ["fixtures": "launch"]), "-fixtures")
        XCTAssertEqual(unusable("app", "-fixtureFeed", "launch", parsed: ["fixtureFeed": "launch"]), "-fixtureFeed")
        XCTAssertEqual(unusable("app", "-fixture"), "-fixture")
    }
}
