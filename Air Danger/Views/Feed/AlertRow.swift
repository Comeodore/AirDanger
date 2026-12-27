import SwiftUI

struct AlertRow: View {
    let alert: ThreatAlert
    let reportNote: String?
    let now: Date

    private var level: ThreatLevel { alert.effectiveVerdict.level }

    private var caption: String {
        alert.wasPushed ? alert.channelName : "\(alert.channelName) · \(tr("без повторного сповіщення"))"
    }

    private var time: String { KyivTime.rowLabel(for: alert.ts, now: now) }

    var body: some View {
        FeedRow(tile: IconTile(level: level, isMuted: !alert.wasPushed)) {
            Text(alert.displayText)
                .lineLimit(4)
        } accessory: {
            Text(time)
                .monospacedDigit()
        } details: {
            Text(caption)
            if let reportNote {
                Text(reportNote)
                    .foregroundStyle(Color(.secondaryLabel))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            [level.title, alert.displayText, caption, reportNote, time]
                .compactMap(\.self)
                .joined(separator: "\n")
        )
    }
}

#Preview {
    List(AppModel.shared.alertsFeed.alerts) { alert in
        AlertRow(alert: alert, reportNote: nil, now: .now)
            .feedRowInsets()
    }
    .feedListStyle()
}
