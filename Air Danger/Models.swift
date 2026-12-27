import Foundation

enum DeviceInfo {
    static let model: String = {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] {
            return simulated
        }
        var system = utsname()
        uname(&system)
        return withUnsafeBytes(of: &system.machine) { buffer in
            String(decoding: buffer.prefix { $0 != 0 }, as: UTF8.self)
        }
    }()

    static let iosVersion: String = {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        let base = "\(version.majorVersion).\(version.minorVersion)"
        return version.patchVersion > 0 ? "\(base).\(version.patchVersion)" : base
    }()
}

struct DeviceRegistration: Codable, Equatable {
    let token: String
    let muted: Bool
    let warnings: Bool
    let sound: String
    let critical: Bool
    let criticalVolume: Double
    let laStartToken: String?
    let laUpdateToken: String?
    let model: String
    let iosVersion: String

    enum CodingKeys: String, CodingKey {
        case token, muted, warnings, sound, critical, model
        case criticalVolume = "critical_volume"
        case laStartToken = "la_start_token"
        case laUpdateToken = "la_update_token"
        case iosVersion = "ios_version"
    }
}

struct DevicePrefs: Codable, Equatable {
    let muted: Bool
    let warnings: Bool
    let sound: String
    let critical: Bool
    let criticalVolume: Double
    let laStartToken: String?
    let laUpdateToken: String?

    enum CodingKeys: String, CodingKey {
        case muted, warnings, sound, critical
        case criticalVolume = "critical_volume"
        case laStartToken = "la_start_token"
        case laUpdateToken = "la_update_token"
    }
}

struct ThreatAlert: Codable, Equatable, Identifiable {
    let id: Int
    let ts: Date
    let channel: String
    let type: String
    let severity: String
    let text: String
    var pushed: Bool? = nil
    var msgId: Int? = nil
    var reviewVerdict: String? = nil

    var review: Verdict? { reviewVerdict.flatMap(Verdict.init(rawValue:)) }

    enum CodingKeys: String, CodingKey {
        case id, ts, channel, type, severity, text, pushed
        case msgId = "msg_id"
        case reviewVerdict = "review_verdict"
    }
}

extension ThreatAlert {
    var verdict: Verdict {
        if type == "all_clear" { return .clear }
        return severity == "inbound" ? .siren : .warning
    }

    var effectiveVerdict: Verdict { review ?? verdict }

    var wasPushed: Bool { pushed ?? true }

    var channelName: String {
        switch channel {
        case "kpszsu": tr("Повітряні сили")
        case "war_monitor": "monitor"
        default: "@\(channel)"
        }
    }

    var displayText: String { text.messageText }

    func isOlder(than other: ThreatAlert) -> Bool {
        ts != other.ts ? ts < other.ts : id < other.id
    }
}

enum Verdict: String, Codable, CaseIterable, Identifiable {
    case nothing, warning, siren, clear

    var id: String { rawValue }
}

struct FeedbackMark: Codable, Equatable {
    let token: String
    let alertId: Int
    let expected: Verdict

    enum CodingKeys: String, CodingKey {
        case token, expected
        case alertId = "alert_id"
    }
}

struct AlertsResponse: Codable, Equatable {
    let alerts: [ThreatAlert]
}

struct AlertSound: Identifiable, Equatable {
    let file: String
    let name: String

    var id: String { file }

    static let defaultFile = "alert.caf"

    static let choices = [
        AlertSound(file: defaultFile, name: tr("Стандартний")),
        AlertSound(file: "pulse.caf", name: tr("Імпульс")),
        AlertSound(file: "opovishchennia.caf", name: tr("Оповіщення")),
    ]

    static func name(of file: String) -> String {
        choices.first { $0.file == file }?.name ?? file
    }
}

extension Data {
    var hexString: String {
        map { String(format: "%02x", $0) }.joined()
    }
}
