import SwiftUI

extension View {
    @ViewBuilder
    func prominentButtonStyle() -> some View {
        if #available(iOS 26, *) {
            buttonStyle(.glassProminent)
        } else {
            buttonStyle(.borderedProminent)
        }
    }

    /// iOS 27 keeps the bar's title clear of the rows under it by itself.
    @ViewBuilder
    func hardTopScrollEdge() -> some View {
        if #available(iOS 27, *) {
            self
        } else if #available(iOS 26, *) {
            scrollEdgeEffectStyle(.hard, for: .top)
        } else {
            self
        }
    }

    @ViewBuilder
    func bottomBar(@ViewBuilder content: () -> some View) -> some View {
        if #available(iOS 26, *) {
            safeAreaBar(edge: .bottom, content: content)
        } else {
            safeAreaInset(edge: .bottom, spacing: 0) {
                content()
                    .frame(maxWidth: .infinity)
                    .background(.bar)
            }
        }
    }

    /// The navigation title stays set, only unseen: a pushed screen names its back button after it.
    func tabTitle(_ title: String) -> some View {
        modifier(TabTitle(title: title))
    }
}

private struct TabTitle: ViewModifier {
    @Environment(\.isTabBarOnTop) private var isTabBarOnTop

    let title: String

    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !isTabBarOnTop {
                    // Hides the centered title.
                    ToolbarItem(placement: .principal) { Text(verbatim: "") }
                    if #available(iOS 26, *) {
                        leadingTitle.sharedBackgroundVisibility(.hidden)
                    } else {
                        leadingTitle
                    }
                }
            }
    }

    private var leadingTitle: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Text(title)
                .font(.title2.bold())
                .fixedSize()
                .accessibilityAddTraits(.isHeader)
        }
    }
}

private extension EnvironmentValues {
    /// So it is on a wide iPad, where the selected tab already names the screen.
    var isTabBarOnTop: Bool {
        if #available(iOS 18, *) {
            tabBarPlacement == .topBar
        } else {
            false
        }
    }
}

#Preview {
    NavigationStack {
        ScrollView {
            Image(systemName: ThreatLevel.launch.symbol)
                .font(.largeTitle)
                .padding()
        }
        .navigationTitle(String("Title"))
        .bottomBar {
            PrimaryActionButton(title: "Continue") {}
                .padding()
        }
    }
}
