import XCTest
@testable import AirDanger

final class DeviceBodyTests: XCTestCase {
    private func keys(_ body: some Encodable) throws -> Set<String> {
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(body))
        return Set(try XCTUnwrap(object as? [String: Any]).keys)
    }

    /// The server ignores a key it does not know, so a misspelled one would go unnoticed.
    func testDeviceBodiesUseTheServerKeys() throws {
        let registration = DeviceRegistration(
            token: "ab01", muted: true, warnings: true, sound: "pulse.caf", critical: true, criticalVolume: 0.5,
            laStartToken: "ab02", laUpdateToken: "ab03", model: "iPhone18,3", iosVersion: "27.2"
        )
        XCTAssertEqual(try keys(registration), [
            "token", "muted", "warnings", "sound", "critical", "critical_volume",
            "la_start_token", "la_update_token", "model", "ios_version",
        ])

        let prefs = DevicePrefs(
            muted: true, warnings: true, sound: "pulse.caf", critical: true, criticalVolume: 0.5,
            laStartToken: "ab02", laUpdateToken: "ab03"
        )
        XCTAssertEqual(try keys(prefs), [
            "muted", "warnings", "sound", "critical", "critical_volume", "la_start_token", "la_update_token",
        ])
    }
}

final class TokenHexTests: XCTestCase {
    func testHexEncoding() {
        XCTAssertEqual(Data([0xAB, 0xCD, 0x01, 0x00]).hexString, "abcd0100")
        XCTAssertEqual(Data().hexString, "")
    }
}

final class ChannelURLTests: XCTestCase {
    func testLinksPointAtTheChannelAndThePostInTelegram() {
        let links: [(URL?, String)] = [
            (AppConfig.channelURL("kpszsu"), "https://t.me/kpszsu"),
            (AppConfig.channelDeepLink("kpszsu"), "tg://resolve?domain=kpszsu"),
            (AppConfig.postURL("kpszsu", post: 102189), "https://t.me/kpszsu/102189"),
            (AppConfig.postDeepLink("kpszsu", post: 102189), "tg://resolve?domain=kpszsu&post=102189"),
        ]
        for (link, expected) in links {
            XCTAssertEqual(link?.absoluteString, expected)
        }
    }
}

final class FeedDecodingTests: XCTestCase {
    private func decode(_ json: String) throws -> [ThreatAlert] {
        try APIClient.decoder.decode(AlertsResponse.self, from: Data(json.utf8)).alerts
    }

    func testFeedFromAServerBeforeFeedbackStillDecodes() throws {
        let alerts = try decode("""
        {"alerts": [{"id": 7, "channel": "kpszsu", "type": "ballistic", "severity": "inbound",
                     "text": "Балістика", "ts": "2026-12-05T06:28:00Z"}]}
        """)
        XCTAssertNil(alerts[0].pushed)
        XCTAssertTrue(alerts[0].wasPushed)
        XCTAssertNil(alerts[0].msgId)
        XCTAssertNil(alerts[0].review)
    }

    func testNewFieldsDecodeAndAnUnknownReviewDoesNotBreakTheFeed() throws {
        let alerts = try decode("""
        {"alerts": [
          {"id": 8, "channel": "kpszsu", "type": "ballistic", "severity": "warning", "text": "a",
           "ts": "2026-12-05T06:28:00.123456Z", "pushed": false, "msg_id": 102189,
           "review_verdict": "nothing"},
          {"id": 9, "channel": "kpszsu", "type": "ballistic", "severity": "warning", "text": "b",
           "ts": "2026-12-05T06:29:00Z", "pushed": true, "msg_id": null, "review_verdict": "later"}
        ]}
        """)
        XCTAssertFalse(alerts[0].wasPushed)
        XCTAssertEqual(alerts[0].msgId, 102189)
        XCTAssertEqual(alerts[0].review, .nothing)
        XCTAssertNil(alerts[1].review)
    }
}

final class FeedbackBodyTests: XCTestCase {
    func testFeedbackBodyUsesTheServerKeys() throws {
        let mark = FeedbackMark(token: "ab01", alertId: 42, expected: .siren)
        let data = try JSONEncoder().encode(mark)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(object["alert_id"] as? Int, 42)
        XCTAssertEqual(object["expected"] as? String, "siren")
        XCTAssertEqual(object["token"] as? String, "ab01")
    }

    func testVerdictOfAFeedEntry() {
        let entries: [(String, String, Verdict)] = [
            ("ballistic", "inbound", .siren),
            ("ballistic", "warning", .warning),
            ("all_clear", "clear", .clear),
            ("cruise", "?", .warning),
        ]
        for (type, severity, verdict) in entries {
            let alert = ThreatAlert(id: 1, ts: .now, channel: "kpszsu", type: type, severity: severity, text: "")
            XCTAssertEqual(alert.verdict, verdict, "\(type), \(severity)")
        }
    }
}

final class FeedPagingTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_765_000_000)

    private func row(_ id: Int, _ minutes: Double) -> ThreatAlert {
        ThreatAlert(id: id, ts: t0.addingTimeInterval(minutes * 60), channel: "kpszsu",
                    type: "ballistic", severity: "inbound", text: "\(id)")
    }

    func testLoadingMoreKeepsEveryRowOnceWhenIdsAreNotInTimeOrder() {
        let first = [row(10, 5), row(8, 4)]
        let second = [row(9, 3), row(8, 4), row(7, 2)]
        let feed = AppModel.appended(second, to: first)
        XCTAssertEqual(feed.map(\.id), [10, 8, 9, 7])
    }

    func testRefreshKeepsOlderRowsByTimeNotById() {
        let existing = [row(10, 5), row(8, 4), row(9, 3), row(7, 2)]
        let fresh = [row(11, 6), row(10, 5), row(8, 4)]
        let feed = AppModel.merged(fresh: fresh, over: existing)
        XCTAssertEqual(feed.map(\.id), [11, 10, 8, 9, 7])
    }

    func testRefreshTakesTheNewestCopyOfARow() {
        var reviewed = row(8, 4)
        reviewed.reviewVerdict = "nothing"
        let feed = AppModel.merged(fresh: [row(10, 5), reviewed], over: [row(10, 5), row(8, 4), row(7, 2)])
        XCTAssertEqual(feed.map(\.id), [10, 8, 7])
        XCTAssertEqual(feed[1].review, .nothing)
    }
}
