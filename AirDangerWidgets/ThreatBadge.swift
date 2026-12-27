import SwiftUI

struct ThreatBadge: View {
    private static let size: CGFloat = 34

    let level: ActivityLevel
    let isStale: Bool

    var body: some View {
        let tint = level.tint(isStale: isStale)
        RoundedRectangle(cornerRadius: Self.size * 0.3, style: .continuous)
            .fill(tint.opacity(0.2))
            .frame(width: Self.size, height: Self.size)
            .overlay {
                Image(systemName: level.symbol)
                    .font(.system(size: Self.size * 0.5, weight: .medium))
                    .foregroundStyle(tint)
            }
            .accessibilityElement()
            .accessibilityLabel(level.name)
    }
}
