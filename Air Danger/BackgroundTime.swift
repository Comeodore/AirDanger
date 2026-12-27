import UIKit

protocol BackgroundTime {
    func run(_ work: @MainActor () async -> Void) async
}

struct SystemBackgroundTime: BackgroundTime {
    func run(_ work: @MainActor () async -> Void) async {
        let assertion = BackgroundAssertion()
        assertion.begin()
        await work()
        assertion.end()
    }
}

private final class BackgroundAssertion {
    private var id = UIBackgroundTaskIdentifier.invalid

    func begin() {
        id = UIApplication.shared.beginBackgroundTask { [weak self] in self?.end() }
    }

    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}
