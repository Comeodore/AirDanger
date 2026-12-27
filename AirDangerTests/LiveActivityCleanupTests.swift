import XCTest
@testable import AirDanger

final class LiveActivityCleanupTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_765_018_800)

    private func content(_ state: String = "active", silentFor silence: TimeInterval) -> ThreatActivityAttributes.ContentState {
        let lastAt = now.timeIntervalSince1970 - silence
        return .init(state: state, type: "ballistic", severity: "warning", text: "", count: 2,
                     startedAt: lastAt - 600, escalatedAt: nil, lastAt: lastAt)
    }

    func testAThreatSilentForItsLifetimeIsForgottenAlsoOnceStale() {
        let silent = content(silentFor: 31 * 60)
        XCTAssertTrue(silent.isForgotten(activityState: .stale, at: now))
        XCTAssertTrue(silent.isForgotten(activityState: .active, at: now))
        XCTAssertFalse(silent.isForgotten(activityState: .dismissed, at: now))
    }

    func testACurrentThreatAndAnAllClearStay() {
        XCTAssertFalse(content(silentFor: 29 * 60).isForgotten(activityState: .active, at: now))
        XCTAssertFalse(content("clear", silentFor: 31 * 60).isForgotten(activityState: .stale, at: now))
    }
}
