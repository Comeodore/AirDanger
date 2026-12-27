import SwiftUI

struct AlertSoundView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Section {
                ForEach(AlertSound.choices, content: row)
            }
            AlertVolumeSection()
        }
        .readableContentMargins()
        .hardTopScrollEdge()
        .sensoryFeedback(.selection, trigger: model.alertSound)
        .navigationTitle(tr("Звук сигналу"))
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { model.stopSoundPreview() }
    }

    private func row(for sound: AlertSound) -> some View {
        let isSelected = model.alertSound == sound.file
        return Button {
            // Apart, so that the preview does not wait for the server.
            Task { await model.setSound(sound.file) }
            Task { await model.previewSound(sound.file) }
        } label: {
            HStack {
                Text(sound.name)
                    .foregroundStyle(Color.primary)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                        .accessibilityHidden(true)
                }
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    NavigationStack {
        AlertSoundView()
    }
    .environment(AppModel.shared)
}
