import SwiftUI

enum ActivityLevel {
    case launch
    case warning
    case allClear
    case ended

    var name: String {
        switch self {
        case .launch: tr("Підтверджений пуск")
        case .warning: tr("Попередження")
        case .allClear: tr("Відбій")
        case .ended: tr("Без нових сигналів")
        }
    }

    var symbol: String {
        switch self {
        case .launch, .warning: "exclamationmark.triangle.fill"
        case .allClear: "checkmark.shield.fill"
        case .ended: "shield.fill"
        }
    }

    /// Not system colors: they follow the device's appearance, and this background is always dark.
    private var tint: Color {
        switch self {
        case .launch: Color(red: 1, green: 0.27, blue: 0.23)
        case .warning: Color(red: 1, green: 0.62, blue: 0.04)
        case .allClear: Color(red: 0.19, green: 0.82, blue: 0.35)
        case .ended: Self.inactiveTint
        }
    }

    func tint(isStale: Bool) -> Color {
        isStale ? Self.inactiveTint : tint
    }

    private static let inactiveTint = Color(white: 0.62)
}
