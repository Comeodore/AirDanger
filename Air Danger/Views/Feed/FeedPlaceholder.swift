import SwiftUI

struct FeedPlaceholder: View {
    private static let alerts = [52, 34, 58, 30, 40, 54, 28].enumerated().map { index, length in
        ThreatAlert(
            id: index, ts: .now, channel: "placeholder", type: "", severity: "",
            text: String(repeating: "x", count: length), reviewVerdict: Verdict.nothing.rawValue
        )
    }

    var body: some View {
        List {
            Section {
                AttackTimingRow(timing: .finished(from: .now, to: .now))
                ForEach(Self.alerts) { alert in
                    AlertRow(alert: alert, reportNote: nil, now: .now)
                        .feedRowInsets()
                }
            } header: {
                FeedSectionHeader(title: tr("Сьогодні"))
            }
        }
        .feedListStyle()
        .redacted(reason: .placeholder)
        .accessibilityElement()
        .accessibilityLabel(tr("Завантаження…"))
    }
}

#Preview {
    FeedPlaceholder()
}
