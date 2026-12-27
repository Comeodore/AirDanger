#if DEBUG
import Foundation

struct DebugFixtures {
    enum Feed: String {
        case launch, warning, clear, quiet, empty
        case offline, stale, staleQuiet, loading, paging, pagingFails
        case incoming
    }

    enum Notifications: String {
        case ok, noCritical, denied, undetermined
        case system
    }

    enum Registration: String {
        case registered, failed
    }

    enum Argument: String, CaseIterable {
        case feed = "fixture"
        case onboarding = "fixtureOnboarding"
        case muted = "fixtureMuted"
        case notifications = "fixtureNotifications"
        case registration = "fixtureRegistration"
        case activity = "fixtureActivity"
    }

    static let current: DebugFixtures? = {
        let arguments = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
        if let unusable = unusableArgument(in: ProcessInfo.processInfo.arguments, parsed: arguments) {
            fatalError("unknown argument \(unusable), or it has no value")
        }
        return DebugFixtures(arguments: arguments)
    }()

    static func unusableArgument(in launchArguments: [String], parsed: [String: Any]) -> String? {
        launchArguments.first { argument in
            guard argument.hasPrefix("-fixture") else { return false }
            let key = String(argument.dropFirst())
            return Argument(rawValue: key) == nil || parsed[key] == nil
        }
    }

    static let deviceToken = Data([0xF1, 0x07, 0x00, 0x01])
    private static let suiteName = "comeodore.airdanger.fixtures"

    let feed: Feed
    let startsWithOnboarding: Bool
    let startsMuted: Bool
    let notifications: Notifications
    let registration: Registration
    let activity: SampleActivity.State?

    init?(arguments: [String: Any]) {
        guard Argument.allCases.contains(where: { arguments[$0.rawValue] != nil }) else { return nil }
        feed = Self.value(of: .feed, in: arguments) ?? .quiet
        startsWithOnboarding = (arguments[Argument.onboarding.rawValue] as? String) == "1"
        startsMuted = (arguments[Argument.muted.rawValue] as? String) == "1"
        notifications = Self.value(of: .notifications, in: arguments) ?? .ok
        registration = Self.value(of: .registration, in: arguments) ?? .registered
        activity = Self.value(of: .activity, in: arguments)
    }

    private static func value<Value: RawRepresentable>(
        of argument: Argument, in arguments: [String: Any]
    ) -> Value? where Value.RawValue == String {
        guard let raw = arguments[argument.rawValue] as? String else { return nil }
        guard let value = Value(rawValue: raw) else {
            fatalError("unknown value \(raw) for -\(argument.rawValue)")
        }
        return value
    }

    func makeModel() -> AppModel {
        let defaults = UserDefaults(suiteName: Self.suiteName)!
        defaults.removePersistentDomain(forName: Self.suiteName)
        defaults.set(!startsWithOnboarding, forKey: "onboarded")
        defaults.set(startsMuted, forKey: "muted")
        defaults.set(Self.deviceToken.hexString, forKey: "deviceToken")
        defaults.set(registration == .registered && !startsWithOnboarding, forKey: "deviceRegistered")
        return AppModel(
            api: FixtureAPI(feed: feed, registration: registration),
            notifications: FixtureNotificationService(notifications),
            defaults: defaults,
            cache: nil
        )
    }

    private static var activityStarted = false

    func startActivityOnce() async {
        guard let activity, !Self.activityStarted else { return }
        Self.activityStarted = true
        await SampleActivity.endAll()
        SampleActivity.start(activity)
    }
}
#endif
