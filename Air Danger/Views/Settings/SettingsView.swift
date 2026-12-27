import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            SetupProblemsSection()
            notifications
            MuteSection()
            appearance
        }
        .readableContentMargins()
        .hardTopScrollEdge()
        .motion(Motion.layout, value: model.isMuted)
        .motion(Motion.layout, value: model.notificationAccess)
        .motion(Motion.layout, value: model.registrationState)
        .tabTitle(tr("Налаштування"))
    }

    private var notifications: some View {
        Section {
            warnings
            NavigationLink {
                AlertSoundView()
            } label: {
                LabeledContent(tr("Звук сигналу"), value: AlertSound.name(of: model.alertSound))
            }
            TestNotificationButton()
        } footer: {
            Text(testPushNote)
        }
    }

    private var testPushNote: String {
        model.criticalAlertsEnabled
            ? tr("Сервер надішле справжнє сповіщення. Сигнал пролунає навіть у беззвучному режимі.")
            : tr("Сервер надішле справжнє сповіщення.")
    }

    private var warnings: some View {
        Toggle(isOn: warningsEnabled) {
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("Попередження про загрозу"))
                if model.notificationsEnabled, !model.isMuted {
                    Text(tr("Сповіщення про пуск надходять завжди."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var warningsEnabled: Binding<Bool> {
        Binding {
            model.warningsEnabled
        } set: { enabled in
            Task { await model.setWarnings(enabled) }
        }
    }

    private var appearance: some View {
        Section {
            @Bindable var model = model
            Picker(tr("Тема"), selection: $model.theme) {
                ForEach(AppTheme.allCases) { theme in
                    Text(theme.name).tag(theme)
                }
            }
            .pickerStyle(.menu)
            .tint(.secondary)
        } footer: {
            Text(tr("Версія \(Bundle.main.versionAndBuild)"))
                .frame(maxWidth: .infinity)
        }
    }
}

private extension Bundle {
    var versionAndBuild: String {
        let version = object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        return "\(version) (\(build))"
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
    .environment(AppModel.shared)
}
