import XCTest
@testable import AirDanger

final class ThreatStatusTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_765_000_000)

    private func alert(
        _ id: Int, _ minutes: Double, _ verdict: Verdict = .warning,
        review: Verdict? = nil, pushed: Bool? = true
    ) -> ThreatAlert {
        ThreatAlert(
            id: id, ts: ago(minutes), channel: "kpszsu",
            type: verdict == .clear ? "all_clear" : "ballistic",
            severity: verdict == .siren ? "inbound" : "warning",
            text: "\(id)", pushed: pushed, reviewVerdict: review?.rawValue
        )
    }

    private func ago(_ minutes: Double) -> Date { now.addingTimeInterval(-minutes * 60) }

    private func status(_ alerts: [ThreatAlert]) -> ThreatStatus {
        ThreatStatus(alerts: alerts, now: now)
    }

    func testNoAlertsIsQuietWithoutAnAlert() {
        let status = status([])
        XCTAssertEqual(status.kind, .quiet)
        XCTAssertNil(status.latestAlert)
    }

    func testEscalationIsSticky() {
        let status = status([alert(4, 1), alert(3, 5, .siren), alert(2, 8, .siren), alert(1, 12)])
        XCTAssertEqual(status.kind, .launch)
        XCTAssertEqual(status.latestAlert?.id, 4)
    }

    func testALaunchOfAnEarlierAttackDoesNotCount() {
        let afterAnAllClear = status([alert(3, 2), alert(2, 5, .clear), alert(1, 6, .siren)])
        XCTAssertEqual(afterAnAllClear.kind, .warning)
        let afterALongPause = status([alert(2, 1), alert(1, 31.1, .siren)])
        XCTAssertEqual(afterALongPause.kind, .warning)
        let inTheSameAttack = status([alert(2, 1), alert(1, 31, .siren)])
        XCTAssertEqual(inTheSameAttack.kind, .launch)
    }

    func testThreatGoesQuietAfterTheLifetime() {
        XCTAssertEqual(status([alert(1, 30, .siren)]).kind, .launch)
        let quiet = status([alert(1, 30.1, .siren)])
        XCTAssertEqual(quiet.kind, .quiet)
        XCTAssertEqual(quiet.latestAlert?.id, 1)
    }

    func testAllClearThenQuiet() {
        let clear = status([alert(2, 5, .clear), alert(1, 9, .siren)])
        XCTAssertEqual(clear.kind, .allClear)
        XCTAssertEqual(clear.latestAlert?.id, 2)
        XCTAssertEqual(status([alert(2, 31, .clear), alert(1, 35, .siren)]).kind, .quiet)
    }

    func testReviewReplacesTheVerdict() {
        XCTAssertEqual(status([alert(1, 1, .warning, review: .siren)]).kind, .launch)
        XCTAssertEqual(status([alert(1, 1, .siren, review: .warning)]).kind, .warning)
        XCTAssertEqual(status([alert(1, 1, .siren, review: .clear)]).kind, .allClear)
    }

    func testAlertsReviewedAsNothingAreSkipped() {
        let status = status([alert(3, 1, .siren, review: .nothing), alert(2, 4), alert(1, 6, .clear, review: .nothing), alert(0, 8)])
        XCTAssertEqual(status.kind, .warning)
        XCTAssertEqual(status.latestAlert?.id, 2)
        XCTAssertNil(self.status([alert(1, 1, review: .nothing)]).latestAlert)
    }

    func testThreatWinsOverAnAllClearOfTheSameMoment() {
        for (threat, clear) in [(1, 2), (2, 1)] {
            let status = status([alert(clear, 3, .clear), alert(threat, 3, .siren), alert(0, 4)])
            XCTAssertEqual(status.kind, .launch)
            XCTAssertEqual(status.latestAlert?.id, threat)
        }
    }

    func testLateRowOlderThanTheAllClearDoesNotReopenTheEpisode() {
        XCTAssertEqual(status([alert(9, 6, .siren), alert(8, 5, .clear), alert(7, 9)]).kind, .allClear)
    }

    func testSilentRowsCount() {
        let status = status([alert(2, 1, .siren, pushed: false), alert(1, 3, pushed: false)])
        XCTAssertEqual(status.kind, .launch)
    }

    func testSignalsDatedInTheFutureAreCurrent() {
        let status = status([alert(2, -5, .siren), alert(1, -6)])
        XCTAssertEqual(status.kind, .launch)
    }
}
