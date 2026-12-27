import SwiftUI

enum ThreatLevel: CaseIterable {
    case launch
    case warning
    case allClear
    case notThreat

    var symbol: String {
        switch self {
        case .launch: "speaker.wave.3.fill"
        case .warning: "bell.and.waves.left.and.right"
        case .allClear: "checkmark.shield"
        case .notThreat: "shield.slash"
        }
    }

    var color: Color {
        switch self {
        case .launch: .red
        case .warning: .orange
        case .allClear: .green
        case .notThreat: .secondary
        }
    }

    var title: String {
        switch self {
        case .launch: tr("Підтверджений пуск")
        case .warning: tr("Попередження")
        case .allClear: tr("Відбій")
        case .notThreat: tr("Не загроза")
        }
    }
}

extension ThreatStatus.Kind {
    var level: ThreatLevel? {
        switch self {
        case .launch: .launch
        case .warning: .warning
        case .allClear: .allClear
        case .quiet: nil
        }
    }
}

extension Verdict {
    var level: ThreatLevel {
        switch self {
        case .siren: .launch
        case .warning: .warning
        case .clear: .allClear
        case .nothing: .notThreat
        }
    }
}

#Preview {
    List(ThreatLevel.allCases, id: \.self) { level in
        Label {
            Text(level.title)
        } icon: {
            IconTile(level: level)
        }
    }
}
