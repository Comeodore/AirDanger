import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    private var isSessionActive: Bool {
        scenePhase == .active && model.onboarded
    }

    var body: some View {
        ZStack {
            if model.onboarded {
                tabs
                    .transition(.opacity)
            } else {
                OnboardingView()
                    .transition(.opacity)
            }
        }
        .motion(Motion.layout, value: model.onboarded)
        .task(id: isSessionActive) {
            guard isSessionActive else { return }
            await model.runForegroundSession()
        }
    }

    private var tabs: some View {
        @Bindable var model = model
        return TabView(selection: $model.selectedTab) {
            NavigationStack { ThreatsScreen() }
                .tabItem { Label(tr("Загрози"), systemImage: "exclamationmark.triangle.fill") }
                .tag(AppModel.Tab.threats)
            NavigationStack { SettingsView() }
                .tabItem { Label(tr("Налаштування"), systemImage: "gearshape.fill") }
                .tag(AppModel.Tab.settings)
        }
    }
}

#Preview {
    RootView()
        .environment(AppModel.shared)
}
