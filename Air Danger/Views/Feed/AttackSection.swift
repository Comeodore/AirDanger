import Foundation

struct AttackSection: Identifiable, Equatable {
    let attack: Attack
    let dayAbove: Date?

    var id: Int { attack.oldest.id }

    static func sections(from alerts: [ThreatAlert]) -> [AttackSection] {
        var lastDay: Date?
        return Attack.attacks(from: alerts).map { attack in
            let day = KyivTime.day(of: attack.newest.ts)
            defer { lastDay = day }
            return AttackSection(attack: attack, dayAbove: day == lastDay ? nil : day)
        }
    }
}
