#if DEBUG
import Foundation

enum SampleFeed {
    static func alerts(for feed: DebugFixtures.Feed, now: Date) -> [ThreatAlert] {
        let rows: [Row] = switch feed {
        case .launch, .stale: activeLaunch + pastEpisode + history(now: now)
        case .warning: activeWarning + pastEpisode + history(now: now)
        case .clear: endedLaunch + pastEpisode + history(now: now)
        case .quiet, .staleQuiet, .incoming: history(now: now)
        case .paging, .pagingFails: activeWarning + longHistory
        case .empty, .offline, .loading: []
        }
        return rows.enumerated().map { index, row in row.alert(id: 1000 - index, now: now) }
    }

    static func arrival(_ index: Int, now: Date) -> ThreatAlert? {
        arrivals.indices.contains(index) ? arrivals[index].alert(id: 1001 + index, now: now) : nil
    }

    private struct Row {
        enum Kind { case launch, irbmLaunch, warning, clear }

        let minutesAgo: Double
        let kind: Kind
        let channel: String
        let text: String
        var pushed = true
        var review: Verdict?

        func alert(id: Int, now: Date) -> ThreatAlert {
            let type = switch kind {
            case .launch, .warning: "ballistic"
            case .irbmLaunch: "irbm"
            case .clear: "all_clear"
            }
            let severity = switch kind {
            case .launch, .irbmLaunch: "inbound"
            case .warning: "warning"
            case .clear: "clear"
            }
            return ThreatAlert(
                id: id, ts: now.addingTimeInterval(-minutesAgo * 60), channel: channel,
                type: type, severity: severity, text: text, pushed: pushed,
                msgId: 100_000 + id, reviewVerdict: review?.rawValue
            )
        }
    }

    private static let hour = 60.0
    private static let day = 24 * hour

    private static let arrivals = [
        Row(minutesAgo: 0, kind: .warning, channel: "kpszsu",
            text: "⚠️ Загроза застосування балістичного озброєння з північного сходу."),
        Row(minutesAgo: 0, kind: .launch, channel: "rocketskyiv",
            text: "‼️ Балістика на Київ! Негайно в укриття!"),
        Row(minutesAgo: 0, kind: .clear, channel: "kpszsu",
            text: "🟢 Відбій загрози застосування балістичного озброєння."),
    ]

    private static let activeLaunch = [
        Row(minutesAgo: 0.7, kind: .launch, channel: "war_monitor",
            text: "🚀 Ще 2 балістичні на Київ, підліт 2–3 хвилини!", pushed: false),
        Row(minutesAgo: 1.5, kind: .launch, channel: "rocketskyiv",
            text: "‼️ Балістика на Київ! Негайно в укриття!", pushed: false),
        Row(minutesAgo: 2.2, kind: .launch, channel: "kpszsu",
            text: "🚀 Швидкісна ціль на Київ з півночі."),
        Row(minutesAgo: 4, kind: .warning, channel: "war_monitor",
            text: "Можлива підготовка до пуску балістики з Брянщини", pushed: false),
        Row(minutesAgo: 6, kind: .warning, channel: "kpszsu",
            text: "⚠️ Загроза застосування балістичного озброєння з північного сходу."),
    ]

    private static let activeWarning = [
        Row(minutesAgo: 3, kind: .warning, channel: "rocketskyiv",
            text: "Київ, увага: можливі пуски балістики найближчим часом. Будьте поруч з укриттям.",
            pushed: false),
        Row(minutesAgo: 8, kind: .warning, channel: "kpszsu",
            text: "⚠️ Загроза застосування балістичного озброєння з північного сходу."),
    ]

    private static let endedLaunch = [
        Row(minutesAgo: 5, kind: .clear, channel: "kpszsu",
            text: "🟢 Відбій загрози застосування балістичного озброєння."),
        Row(minutesAgo: 17, kind: .launch, channel: "rocketskyiv",
            text: "Балістика на Київ!", pushed: false),
        Row(minutesAgo: 19, kind: .launch, channel: "kpszsu",
            text: "🚀 Швидкісна ціль на Київ з північного сходу."),
        Row(minutesAgo: 24, kind: .warning, channel: "kpszsu",
            text: "⚠️ Загроза застосування балістичного озброєння з північного сходу."),
    ]

    private static let pastEpisode = [
        Row(minutesAgo: 5 * hour, kind: .clear, channel: "kpszsu",
            text: "Відбій загрози балістики."),
        Row(minutesAgo: 5 * hour + 22, kind: .warning, channel: "war_monitor",
            text: "Активність тактичної авіації на східному напрямку, для Києва загрози немає",
            review: .nothing),
        Row(minutesAgo: 5 * hour + 25, kind: .warning, channel: "kpszsu",
            text: "⚠️ Загроза балістики з півдня."),
    ]

    private static func history(now: Date) -> [Row] {
        yesterday + midnightAttack(now: now) + older
    }

    private static let yesterday = [
        Row(minutesAgo: day + 10, kind: .clear, channel: "kpszsu",
            text: "🟢 Відбій загрози застосування балістичного озброєння."),
        Row(minutesAgo: day + 21, kind: .warning, channel: "rocketskyiv",
            text: "Вибухи в Києві. Не залишайте укриття до відбою.", pushed: false, review: .siren),
        Row(minutesAgo: day + 23, kind: .launch, channel: "kpszsu",
            text: "🚀 Балістика курсом на Київ із Курщини."),
        Row(minutesAgo: day + 3 * hour, kind: .clear, channel: "war_monitor",
            text: "Відбій по балістиці", pushed: false),
        Row(minutesAgo: day + 3 * hour + 1, kind: .clear, channel: "kpszsu",
            text: "🟢 Відбій загрози застосування балістичного озброєння."),
        Row(minutesAgo: day + 3 * hour + 27, kind: .launch, channel: "rocketskyiv",
            text: "Повторно балістика на Київ!", pushed: false),
        Row(minutesAgo: day + 3 * hour + 50, kind: .launch, channel: "kpszsu",
            text: "🚀 Швидкісна ціль на Київ з північного сходу."),
        Row(minutesAgo: day + 3 * hour + 72, kind: .warning, channel: "kpszsu",
            text: "⚠️ Загроза застосування балістичного озброєння з північного сходу."),
    ]

    private static func midnightAttack(now: Date) -> [Row] {
        let midnight = now.timeIntervalSince(KyivTime.day(of: now)) / 60 + 2 * day
        return [
            Row(minutesAgo: midnight - 12, kind: .clear, channel: "kpszsu",
                text: "Відбій загрози балістики."),
            Row(minutesAgo: midnight + 7, kind: .warning, channel: "kpszsu",
                text: "⚠️ Загроза балістики з півдня."),
        ]
    }

    private static let older = [
        Row(minutesAgo: 3 * day + 2 * hour, kind: .irbmLaunch, channel: "war_monitor",
            text: "Зафіксовано пуск МБР з полігону Капустин Яр. Ціль може досягти столиці за кілька хвилин, прямуйте в укриття та залишайтеся там до офіційного відбою."),
        Row(minutesAgo: 3 * day + 2 * hour + 9, kind: .warning, channel: "war_monitor",
            text: "Підвищена активність на полігоні Капустин Яр"),
        Row(minutesAgo: 9 * day, kind: .clear, channel: "kpszsu",
            text: "Відбій загрози балістики."),
        Row(minutesAgo: 9 * day + 14, kind: .warning, channel: "kpszsu",
            text: "⚠️ Загроза застосування балістичного озброєння зі сходу."),
    ]

    private static let longHistory = (0..<125).map { index in
        let kinds: [Row.Kind] = [.clear, .launch, .warning]
        let texts = ["Відбій загрози балістики.", "🚀 Балістика на Київ!", "⚠️ Загроза балістики з північного сходу."]
        return Row(minutesAgo: Double(index / 3 + 1) * 5 * hour + Double(index % 3) * 8, kind: kinds[index % 3],
                   channel: "kpszsu", text: "\(texts[index % 3]) (\(index))")
    }
}
#endif
