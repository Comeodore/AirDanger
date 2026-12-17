import XCTest
@testable import AirDanger

final class RegistrationBodyTests: XCTestCase {
    func testBodyCarriesTokenPrefsAndDevice() throws {
        let body = AppModel.shared.registrationBody(token: "ab01")

        XCTAssertEqual(body.token, "ab01")
        XCTAssertEqual(body.model, DeviceInfo.model)
        XCTAssertEqual(body.iosVersion, DeviceInfo.iosVersion)

        let data = try JSONEncoder().encode(body)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(object["token"] as? String, "ab01")
        for key in ["warnings", "sound", "critical", "critical_volume", "model", "ios_version"] {
            XCTAssertNotNil(object[key], key)
        }
    }
}

final class TokenHexTests: XCTestCase {
    func testHexEncoding() {
        XCTAssertEqual(Data([0xAB, 0xCD, 0x01, 0x00]).hexString, "abcd0100")
        XCTAssertEqual(Data().hexString, "")
    }
}

final class ChannelURLTests: XCTestCase {
    func testChannelURLPointsAtTelegram() {
        XCTAssertEqual(AppConfig.channelURL().absoluteString, "https://t.me/kyiv_nebo")
        XCTAssertEqual(AppConfig.channelDeepLink()?.absoluteString, "tg://resolve?domain=kyiv_nebo")
    }

    func testPostURLPointsAtThePost() {
        XCTAssertEqual(AppConfig.postURL("kpszsu", post: 102189).absoluteString,
                       "https://t.me/kpszsu/102189")
        XCTAssertEqual(AppConfig.postDeepLink("kpszsu", post: 102189)?.absoluteString,
                       "tg://resolve?domain=kpszsu&post=102189")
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
        func alert(_ type: String, _ severity: String) -> ThreatAlert {
            ThreatAlert(id: 1, ts: .now, channel: "kpszsu", type: type, severity: severity, text: "")
        }
        XCTAssertEqual(alert("ballistic", "inbound").verdict, .siren)
        XCTAssertEqual(alert("ballistic", "warning").verdict, .warning)
        XCTAssertEqual(alert("all_clear", "clear").verdict, .clear)
    }
}

final class FeedPagingTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_765_000_000)

    private func row(_ id: Int, _ minutes: Double) -> ThreatAlert {
        ThreatAlert(id: id, ts: t0.addingTimeInterval(minutes * 60), channel: "kpszsu",
                    type: "ballistic", severity: "inbound", text: "\(id)")
    }

    // Row 9 was reported late: newer id, older post than row 8.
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
