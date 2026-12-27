import SwiftUI

extension View {
    /// Not `preferredColorScheme`: it switches at once, without a cross-fade.
    func appTheme(_ theme: AppTheme) -> some View {
        onChange(of: theme, initial: true) { old, new in
            let windows = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap(\.windows)
            for window in windows {
                window.apply(new.interfaceStyle, animated: old != new)
            }
        }
    }
}

private extension AppTheme {
    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }
}

private extension UIWindow {
    static let themeFadeDuration = 0.35

    func apply(_ style: UIUserInterfaceStyle, animated: Bool) {
        guard animated else {
            overrideUserInterfaceStyle = style
            return
        }
        UIView.transition(
            with: self,
            duration: Self.themeFadeDuration,
            options: [.transitionCrossDissolve, .allowUserInteraction]
        ) {
            self.overrideUserInterfaceStyle = style
        }
    }
}
