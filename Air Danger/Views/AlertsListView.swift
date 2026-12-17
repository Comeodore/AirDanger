import SwiftUI

extension ThreatAlert {
    var typeName: String {
        switch type {
        case "ballistic": "Балістика"
        case "irbm": "МБР"
        case "all_clear": "Відбій"
        default: "Загроза"
        }
    }

    var isInbound: Bool { severity == "inbound" }

    var isAllClear: Bool { type == "all_clear" }

    var verdict: Verdict { isAllClear ? .clear : (isInbound ? .siren : .warning) }

    /// false: decided, but kept silent by the cooldown after an earlier push.
    var wasPushed: Bool { pushed ?? true }

    var channelName: String {
        switch channel {
        case "kyiv_nebo": "Київське небо"
        case "war_monitor": "monitor"
        default: "@\(channel)"
        }
    }

    var displayText: String {
        let collapsed = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return String(collapsed.drop { !$0.isLetter && !$0.isNumber })
    }

    var iconName: String {
        if isAllClear {
            return "checkmark.shield"
        }
        return isInbound ? "speaker.wave.3.fill" : "bell.and.waves.left.and.right"
    }

    var tint: Color {
        if isAllClear {
            return .green
        }
        return isInbound ? .red : Palette.amberIcon
    }
}

struct AlertRow: View {
    let alert: ThreatAlert
    let now: Date
    var textLineLimit: Int? = 3
    var mark: Verdict? = nil

    private var caption: String {
        alert.wasPushed ? alert.channelName : "\(alert.channelName) · \(tr("без сповіщення"))"
    }

    private var correction: String? {
        if let review = alert.review {
            return tr("Перевірено: мало бути — \(review.title)")
        }
        if let mark {
            return tr("Позначено: мало бути — \(mark.title)")
        }
        return nil
    }

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(alert.tint.opacity(alert.wasPushed ? 0.16 : 0.07))
                .frame(width: 30, height: 30)
                .overlay {
                    Image(systemName: alert.iconName)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(alert.tint.opacity(alert.wasPushed ? 1 : 0.45))
                }
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(alert.displayText)
                        .font(.subheadline)
                        .foregroundStyle(Color(.label))
                        .lineLimit(textLineLimit)
                    Spacer(minLength: 0)
                    Text(KyivTime.rowLabel(for: alert.ts, now: now))
                        .font(.caption)
                        .foregroundStyle(Color(.tertiaryLabel))
                }
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(Color(.tertiaryLabel))
                if let correction {
                    Label(correction, systemImage: "exclamationmark.bubble")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
    }
}

private struct DaySection: Identifiable {
    let day: Date
    var alerts: [ThreatAlert]
    var id: Date { day }
}

struct AlertsListView: View {
    @Environment(AppModel.self) private var model
    @State private var notice: String?

    var body: some View {
        Group {
            switch model.alertsFeed {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .unavailable:
                ContentUnavailableView(
                    tr("Стрічка недоступна"),
                    systemImage: "wifi.slash",
                    description: Text(tr("Не вдалося завантажити останні загрози. Потягніть униз, щоб спробувати ще раз."))
                )
            case .loaded(let alerts) where alerts.isEmpty:
                ContentUnavailableView(
                    tr("Загроз не зафіксовано"),
                    systemImage: "checkmark.shield",
                    description: Text(tr("Щойно моніторингові канали повідомлять про загрозу для Києва, вона з’явиться тут."))
                )
            case .loaded(let alerts):
                TimelineView(.everyMinute) { context in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(sections(from: alerts)) { section in
                                sectionHeader(
                                    KyivTime.sectionTitle(for: section.day, now: context.date)
                                )
                                sectionCard(section, now: context.date)
                            }
                            if !model.alertsExhausted {
                                ProgressView()
                                    .padding(.vertical, 16)
                                    .onAppear {
                                        Task { await model.loadMoreAlerts() }
                                    }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .readableColumn()
                    }
                }
            }
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .refreshable { await model.refreshAlerts() }
        .alert(notice ?? "", isPresented: Binding(
            get: { notice != nil },
            set: { if !$0 { notice = nil } }
        )) {
            Button("OK", role: .cancel) {}
        }
        .navigationTitle(tr("Загрози"))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if model.alertsFeed == .loading {
                await model.refreshAlerts()
            }
        }
    }

    private func sections(from alerts: [ThreatAlert]) -> [DaySection] {
        var result: [DaySection] = []
        for alert in alerts {
            let day = KyivTime.day(of: alert.ts)
            if result.last?.day == day {
                result[result.count - 1].alerts.append(alert)
            } else {
                result.append(DaySection(day: day, alerts: [alert]))
            }
        }
        return result
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 16)
            .padding(.bottom, 7)
    }

    private func sectionCard(_ section: DaySection, now: Date) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(section.alerts.enumerated()), id: \.element.id) { index, alert in
                if index > 0 {
                    HairlineDivider()
                }
                Button {
                    model.openPost(of: alert)
                } label: {
                    AlertRow(alert: alert, now: now, textLineLimit: nil, mark: model.marks[alert.id])
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .contextMenu { menu(for: alert) }
            }
        }
        .background(
            Color(.secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: Palette.cardRadius, style: .continuous)
        )
        .padding(.bottom, 14)
    }
}

extension AlertsListView {
    @ViewBuilder
    fileprivate func menu(for alert: ThreatAlert) -> some View {
        Section(tr("Розпізнано неправильно. Мало бути:")) {
            ForEach(Verdict.allCases.filter { $0 != alert.verdict }) { verdict in
                Button(verdict.title) {
                    Task {
                        let outcome = await model.mark(alert, as: verdict)
                        notice = Self.message(for: outcome)
                    }
                }
            }
        }
        if model.marks[alert.id] != nil {
            Button {
                Task {
                    let outcome = await model.unmark(alert)
                    notice = Self.message(for: outcome)
                }
            } label: {
                Label(tr("Скасувати позначку"), systemImage: "arrow.uturn.backward")
            }
        }
        Button {
            model.openPost(of: alert)
        } label: {
            Label(tr("Відкрити в Telegram"), systemImage: "paperplane")
        }
    }

    fileprivate static func message(for outcome: AppModel.MarkOutcome) -> String? {
        switch outcome {
        case .done:
            nil
        case .notRegistered:
            tr("Позначка прив’язується до пристрою, а він ще не зареєстрований. Увімкніть сповіщення й спробуйте ще раз.")
        case .underReview:
            tr("Цю позначку вже перевіряють, скасувати її не можна.")
        case .failed:
            tr("Не вдалося надіслати. Спробуйте пізніше.")
        }
    }
}

#Preview {
    NavigationStack {
        AlertsListView()
            .environment(AppModel.shared)
    }
}
