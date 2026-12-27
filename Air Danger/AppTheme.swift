import Foundation

enum AppTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var name: String {
        switch self {
        case .system: tr("Системна")
        case .light: tr("Світла")
        case .dark: tr("Темна")
        }
    }
}
