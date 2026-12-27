import SwiftUI

struct IconTile: View {
    private static let side: CGFloat = 30
    private static let cornerRadius: CGFloat = 9

    private let symbol: String
    private let color: Color
    private let isMuted: Bool

    @Environment(\.colorSchemeContrast) private var contrast

    init(symbol: String, color: Color) {
        self.symbol = symbol
        self.color = color
        isMuted = false
    }

    init(level: ThreatLevel, isMuted: Bool = false) {
        symbol = level.symbol
        color = level.color
        self.isMuted = isMuted
    }

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(color)
            .frame(width: Self.side, height: Self.side)
            .background(
                color.softFill(contrast),
                in: .rect(cornerRadius: Self.cornerRadius, style: .continuous)
            )
            .opacity(isMuted ? 0.45 : 1)
            .accessibilityHidden(true)
    }
}

extension Color {
    func softFill(_ contrast: ColorSchemeContrast) -> Color {
        opacity(contrast == .increased ? 0.3 : 0.16)
    }
}

#Preview {
    HStack(spacing: 16) {
        ForEach(ThreatLevel.allCases, id: \.self) { IconTile(level: $0) }
        IconTile(level: .launch, isMuted: true)
        IconTile(symbol: "wifi.slash", color: .secondary)
    }
}
