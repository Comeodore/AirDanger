import SwiftUI

struct MuteSection: View {
    @Environment(AppModel.self) private var model
    @State private var isConfirming = false

    var body: some View {
        Section {
            Toggle(tr("Тимчасово вимкнути всі сповіщення"), isOn: muted)
        } footer: {
            if model.isMuted {
                Text(tr("Сповіщення про пуск теж не надійдуть."))
            }
        }
        .alert(tr("Вимкнути всі сповіщення?"), isPresented: $isConfirming) {
            Button(tr("Вимкнути"), role: .destructive) { setMuted(true) }
            Button(tr("Скасувати"), role: .cancel) {}
        } message: {
            Text(tr("Ви не отримуватимете сповіщень ні про попередження, ні про пуски, доки не вимкнете цей перемикач."))
        }
    }

    private var muted: Binding<Bool> {
        Binding {
            model.isMuted
        } set: { isMuted in
            if isMuted {
                isConfirming = true
            } else {
                setMuted(false)
            }
        }
    }

    private func setMuted(_ isMuted: Bool) {
        Task { await model.setMuted(isMuted) }
    }
}
