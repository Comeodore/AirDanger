import XCTest
@testable import AirDanger

/// 13:00 in Kyiv.
private let now = Date(timeIntervalSince1970: 1_765_018_800)

private func alert(_ id: Int, _ date: Date, _ verdict: Verdict = .warning, review: Verdict? = nil) -> ThreatAlert {
    ThreatAlert(
        id: id, ts: date, channel: "kpszsu",
        type: verdict == .clear ? "all_clear" : "ballistic",
        severity: verdict == .siren ? "inbound" : "warning",
        text: "\(id)", reviewVerdict: review?.rawValue
    )
}

private func alert(_ id: Int, minutesAgo: Double, _ verdict: Verdict = .warning, review: Verdict? = nil) -> ThreatAlert {
    alert(id, now.addingTimeInterval(-minutesAgo * 60), verdict, review: review)
}

final class AttackTests: XCTestCase {
    private func grouped(_ alerts: [ThreatAlert]) -> [[Int]] {
        Attack.attacks(from: alerts).map { $0.alerts.map(\.id) }
    }

    func testAPauseLongerThanTheLifetimeStartsAnAttack() {
        XCTAssertEqual(grouped([alert(2, minutesAgo: 10), alert(1, minutesAgo: 40)]), [[2, 1]])
        XCTAssertEqual(grouped([alert(2, minutesAgo: 10), alert(1, minutesAgo: 40.1)]), [[2], [1]])
    }

    func testAllClearsInARowStayInTheAttackTheyClose() {
        let alerts = [
            alert(5, minutesAgo: 1), alert(4, minutesAgo: 5, .clear), alert(3, minutesAgo: 6, .clear),
            alert(2, minutesAgo: 7, .clear), alert(1, minutesAgo: 9),
        ]
        XCTAssertEqual(grouped(alerts), [[5], [4, 3, 2, 1]])
    }

    func testALateAllClearStandsAlone() {
        XCTAssertEqual(grouped([alert(2, minutesAgo: 1, .clear), alert(1, minutesAgo: 50)]), [[2], [1]])
    }

    func testTheReviewedVerdictDecidesWhatIsAnAllClear() {
        let notClear = [alert(3, minutesAgo: 1), alert(2, minutesAgo: 2, .clear, review: .nothing), alert(1, minutesAgo: 3)]
        XCTAssertEqual(grouped(notClear), [[3, 2, 1]])
        let clear = [alert(3, minutesAgo: 1), alert(2, minutesAgo: 2, review: .clear), alert(1, minutesAgo: 3)]
        XCTAssertEqual(grouped(clear), [[3], [2, 1]])
    }

    func testAnAlertThatIsNotAThreatStaysInTheAttackItCameDuring() {
        let alerts = [
            alert(4, minutesAgo: 1, review: .nothing), alert(3, minutesAgo: 5),
            alert(2, minutesAgo: 8, review: .nothing), alert(1, minutesAgo: 10),
        ]
        XCTAssertEqual(grouped(alerts), [[4, 3, 2, 1]])
    }

    func testAnAlertThatIsNotAThreatNeitherStartsNorProlongsAnAttack() {
        let afterAllClear = [
            alert(3, minutesAgo: 1, review: .nothing), alert(2, minutesAgo: 5, .clear), alert(1, minutesAgo: 10, .siren),
        ]
        XCTAssertEqual(grouped(afterAllClear), [[3], [2, 1]])
        let before = [alert(2, minutesAgo: 5), alert(1, minutesAgo: 10, review: .nothing)]
        XCTAssertEqual(grouped(before), [[2], [1]])
        let between = [alert(3, minutesAgo: 5), alert(2, minutesAgo: 25, review: .nothing), alert(1, minutesAgo: 45)]
        XCTAssertEqual(grouped(between), [[3], [2, 1]])
    }

    func testAnAttackIsOngoingUntilAnAllClearOrALongSilence() throws {
        func isOngoing(_ alerts: ThreatAlert...) throws -> Bool {
            try XCTUnwrap(Attack.attacks(from: alerts).first).isOngoing(at: now)
        }
        XCTAssertTrue(try isOngoing(alert(1, minutesAgo: 30)))
        XCTAssertFalse(try isOngoing(alert(1, minutesAgo: 30.1)))
        XCTAssertFalse(try isOngoing(alert(2, minutesAgo: 1, .clear), alert(1, minutesAgo: 3)))
        XCTAssertTrue(try isOngoing(alert(2, minutesAgo: 1, review: .nothing), alert(1, minutesAgo: 3)))
        XCTAssertFalse(try isOngoing(alert(2, minutesAgo: 1, review: .nothing), alert(1, minutesAgo: 31)))
        XCTAssertFalse(try isOngoing(alert(1, minutesAgo: 1, review: .nothing)))
    }
}

final class AttackSectionTests: XCTestCase {
    func testTheDayStandsAboveItsFirstAttackOnly() {
        let sections = AttackSection.sections(from: [
            alert(3, minutesAgo: 5), alert(2, minutesAgo: 120), alert(1, minutesAgo: 26 * 60),
        ])
        let today = KyivTime.day(of: now)
        let yesterday = KyivTime.day(of: now.addingTimeInterval(-26 * 60 * 60))
        XCTAssertEqual(sections.map(\.dayAbove), [today, nil, yesterday])
    }

    func testAnAttackAcrossMidnightStaysWholeOnTheDayOfItsNewestAlert() {
        let midnight = KyivTime.day(of: now)
        let sections = AttackSection.sections(from: [
            alert(3, midnight.addingTimeInterval(300), .clear), alert(2, midnight.addingTimeInterval(-300)),
            alert(1, midnight.addingTimeInterval(-7200)),
        ])
        XCTAssertEqual(sections.map { $0.attack.alerts.map(\.id) }, [[3, 2], [1]])
        XCTAssertEqual(sections.map(\.dayAbove), [midnight, KyivTime.day(of: midnight.addingTimeInterval(-1))])
    }

    func testANewAlertKeepsTheIdentityOfItsAttack() {
        let before = [alert(2, minutesAgo: 5), alert(1, minutesAgo: 9)]
        let after = [alert(3, minutesAgo: 1)] + before
        XCTAssertEqual(AttackSection.sections(from: after).map(\.id), AttackSection.sections(from: before).map(\.id))
    }
}

final class AttackTimingTests: XCTestCase {
    private func timing(_ alerts: ThreatAlert...) throws -> AttackTiming {
        AttackTiming(of: try XCTUnwrap(Attack.attacks(from: alerts).first), now: now)
    }

    private func duration(_ ukrainian: String, _ english: String) -> String {
        AppLanguage.current == .uk ? ukrainian : english
    }

    func testAnOngoingAttackShowsOnlyItsStart() throws {
        let time = "12:35"
        let timing = try timing(alert(2, minutesAgo: 5), alert(1, minutesAgo: 25))
        XCTAssertEqual(timing.range, tr("з \(time)"))
        XCTAssertNil(timing.duration)
    }

    func testAFinishedAttackShowsBothTimesAndItsDuration() throws {
        let attacks = [
            (try timing(alert(3, minutesAgo: 60, .clear), alert(2, minutesAgo: 80), alert(1, minutesAgo: 103)),
             "11:17 – 12:00", duration("43 хв", "43min")),
            (try timing(alert(4, minutesAgo: 60, .clear), alert(3, minutesAgo: 85), alert(2, minutesAgo: 110),
                        alert(1, minutesAgo: 132)),
             "10:48 – 12:00", duration("1 год 12 хв", "1hr 12min")),
            (try timing(alert(2, minutesAgo: 60, .clear), alert(1, minutesAgo: 70.5)),
             "11:49 – 12:00", duration("11 хв", "11min")),
        ]
        for (timing, range, duration) in attacks {
            XCTAssertEqual(timing.range, range)
            XCTAssertEqual(timing.duration, duration, range)
        }
    }

    func testAnAttackWithinAMinuteShowsOneTime() throws {
        let single = try timing(alert(1, minutesAgo: 60))
        XCTAssertEqual(single.range, "12:00")
        XCTAssertNil(single.duration)
        let brief = try timing(alert(2, minutesAgo: 59.5, .clear), alert(1, minutesAgo: 60.4))
        XCTAssertEqual(brief.range, "11:59")
        XCTAssertNil(brief.duration)
    }

    func testAnAttackEndsWithItsLastSignal() throws {
        let timing = try timing(alert(3, minutesAgo: 50, review: .nothing), alert(2, minutesAgo: 60), alert(1, minutesAgo: 80))
        XCTAssertEqual(timing.range, "11:40 – 12:00")
    }

    func testACardWithoutAThreatShowsAndSpeaksOnlyItsTime() throws {
        let cards = [
            try timing(alert(1, minutesAgo: 1, review: .nothing)),
            try timing(alert(2, minutesAgo: 0, review: .nothing), alert(1, minutesAgo: 1, review: .nothing)),
            try timing(alert(2, minutesAgo: 0, .clear), alert(1, minutesAgo: 1, .clear)),
        ]
        for card in cards {
            XCTAssertEqual(card.range, "12:59")
            XCTAssertEqual(card.spokenText, "12:59")
            XCTAssertNil(card.duration)
        }
        let time = "12:00"
        XCTAssertEqual(try timing(alert(1, minutesAgo: 60)).spokenText, tr("Загроза о \(time)"))
    }
}
