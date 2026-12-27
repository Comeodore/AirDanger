import SwiftUI

struct AlertVolumeSection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    private var volume: AlertVolume { AlertVolume(value: model.criticalVolume) }

    var body: some View {
        if model.criticalAlertsEnabled {
            Section {
                slider
            } header: {
                HStack {
                    Text(tr("Гучність"))
                    Spacer()
                    Text(volume.percent)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: volume.value))
                        .motion(Motion.fade, value: volume.percent)
                        .accessibilityHidden(true)
                }
            } footer: {
                Text(footer)
            }
        } else {
            Section {
                AllowNotificationsButton(title: tr("Увімкнути критичні сповіщення"))
            } header: {
                Text(tr("Гучність"))
            } footer: {
                Text(tr("Гучність можна змінити лише для критичних сповіщень."))
            }
        }
    }

    private var slider: some View {
        @Bindable var model = model
        return Slider(
            value: $model.criticalVolume,
            in: AppModel.minCriticalVolume...AppModel.maxCriticalVolume
        ) {
            Text(tr("Гучність"))
        } minimumValueLabel: {
            speaker("speaker.fill")
        } maximumValueLabel: {
            speaker("speaker.wave.3.fill")
        } onEditingChanged: { isEditing in
            guard !isEditing else { return }
            commitVolume()
            Task { await model.previewSound(model.alertSound) }
        }
        .accessibilityValue(volume.percent)
        // Without a drag, as with the steps of VoiceOver, the slider may never report an end.
        .onDisappear(perform: commitVolume)
        .onChange(of: scenePhase) {
            if scenePhase != .active { commitVolume() }
        }
    }

    private func commitVolume() {
        Task { await model.commitCriticalVolume() }
    }

    private func speaker(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
    }

    private var footer: String {
        let independence = tr("Не залежить від гучності пристрою та беззвучного режиму.")
        guard volume.isLow else { return independence }
        return independence + " " + tr("За такої гучності сигнал можна не почути.")
    }
}

#Preview {
    Form {
        AlertVolumeSection()
    }
    .environment(AppModel.shared)
}
