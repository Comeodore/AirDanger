import SwiftUI

struct FeedList: View {
    let alerts: [ThreatAlert]
    let now: Date

    @Environment(AppModel.self) private var model

    var body: some View {
        let isStale = model.isFeedStale(at: now)
        List {
            if model.isMuted {
                MutedFeedRow()
                    .feedRowInsets()
            }
            if isStale {
                StaleFeedRow(now: now)
                    .feedRowInsets()
            }
            ForEach(AttackSection.sections(from: alerts)) { section in
                Section {
                    AttackTimingRow(timing: AttackTiming(of: section.attack, now: now))
                    ForEach(section.attack.alerts) { alert in
                        AlertRowButton(alert: alert, now: now)
                            .feedRowInsets()
                    }
                } header: {
                    if let day = section.dayAbove {
                        FeedSectionHeader(title: KyivTime.sectionTitle(for: day, now: now))
                    }
                }
            }
            if !alerts.isEmpty, !model.alertsExhausted {
                LoadMoreRow(lastAlertID: alerts.last?.id)
            }
        }
        .feedListStyle()
        // The list's own background turns white while it has no rows. With rows it must stay: hidden,
        // it leaves the bar's title in the old color when the theme changes on iOS 26.
        .scrollContentBackground(alerts.isEmpty ? .hidden : .automatic)
        .background(Color(.systemGroupedBackground))
        .overlay {
            if alerts.isEmpty { EmptyFeedView() }
        }
        // Only changes on top animate; pages added at the bottom do not.
        .motion(Motion.layout, value: alerts.first?.id)
        .motion(Motion.layout, value: isStale)
        .motion(Motion.layout, value: model.isMuted)
        .answersThreatChanges(model.threatStatus(at: now))
        .reportsMistakes(to: model)
    }
}

private struct EmptyFeedView: View {
    var body: some View {
        ContentUnavailableView(
            tr("Поки немає сигналів"),
            systemImage: "tray",
            description: Text(tr("Тут з’являться повідомлення про загрози для Києва."))
        )
    }
}
