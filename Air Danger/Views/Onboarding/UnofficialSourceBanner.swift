import SwiftUI

struct UnofficialSourceBanner: View {
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.body.weight(.medium))
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("Неофіційне джерело"))
                    .fontWeight(.semibold)
                Text(tr("Завжди реагуйте на офіційну повітряну тривогу та прямуйте в укриття."))
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.orange.softFill(contrast),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    UnofficialSourceBanner()
        .padding()
}
