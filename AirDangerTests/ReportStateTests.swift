import XCTest
@testable import AirDanger

private let now = Date(timeIntervalSince1970: 1_765_000_000)

private func alert(_ id: Int, minutesAgo: Double, _ verdict: Verdict = .warning, review: Verdict? = nil) -> ThreatAlert {
    ThreatAlert(
        id: id, ts: now.addingTimeInterval(-minutesAgo * 60), channel: "kpszsu",
        type: verdict == .clear ? "all_clear" : "ballistic",
        severity: verdict == .siren ? "inbound" : "warning",
        text: "message \(id)", reviewVerdict: review?.rawValue
    )
}

final class ReportStateTests: XCTestCase {
    private func state(_ alert: ThreatAlert, mark: Verdict? = nil, isPending: Bool = false) -> ReportState {
        ReportState(alert: alert, mark: mark, isPending: isPending)
    }

    func testAReportGoesFromOpenThroughSendingToReported() {
        let alert = alert(1, minutesAgo: 1)
        XCTAssertEqual(state(alert), .open)
        XCTAssertEqual(state(alert, isPending: true), .sending)
        XCTAssertEqual(state(alert, mark: .nothing), .reported(.nothing))
        XCTAssertEqual(state(alert, mark: .nothing, isPending: true), .sending)
    }

    func testAReviewOutranksTheReport() {
        XCTAssertEqual(state(alert(1, minutesAgo: 1, review: .siren), mark: .nothing), .corrected(.siren))
        XCTAssertEqual(state(alert(1, minutesAgo: 1, review: .warning), mark: .nothing), .confirmed)
    }

    func testTheLevelIsLowercaseInsideTheNote() {
        let warning = AppLanguage.current == .uk ? "попередження" : "warning"
        XCTAssertEqual(ReportState.reported(.warning).note, tr("Ви вказали: \(warning)"))
        XCTAssertEqual(ReportState.corrected(.warning).note, tr("Виправлено після перевірки: \(warning)"))
        XCTAssertNil(ReportState.confirmed.note)
    }
}
