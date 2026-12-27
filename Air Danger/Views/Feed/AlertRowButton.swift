import SwiftUI

struct AlertRowButton: View {
    let alert: ThreatAlert
    let now: Date

    @Environment(AppModel.self) private var model
    @Environment(MistakeReporter.self) private var reporter

    var body: some View {
        let reportState = model.reportState(of: alert)
        Button {
            model.openPost(of: alert)
        } label: {
            AlertRow(alert: alert, reportNote: reportState.note, now: now)
        }
        .accessibilityHint(tr("Відкрити в Telegram"))
        .contextMenu {
            reportItems(for: reportState)
            Button(tr("Відкрити в Telegram"), systemImage: "paperplane") {
                model.openPost(of: alert)
            }
        }
        .motion(Motion.layout, value: reportState)
    }

    @ViewBuilder
    private func reportItems(for state: ReportState) -> some View {
        switch state {
        case .open:
            verdictChoices
        case .reported:
            verdictChoices
            Button(tr("Скасувати повідомлення про помилку"), systemImage: "arrow.uturn.backward") {
                reporter.undo(alert)
            }
        case .sending, .corrected, .confirmed:
            EmptyView()
        }
    }

    private var verdictChoices: some View {
        Section(tr("Насправді це:")) {
            ForEach(Verdict.allCases.filter { $0 != alert.verdict }) { verdict in
                Button(verdict.level.title) { reporter.report(alert, as: verdict) }
            }
        }
    }
}
