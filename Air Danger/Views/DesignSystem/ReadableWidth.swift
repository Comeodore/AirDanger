import SwiftUI

extension View {
    func readableContentMargins() -> some View {
        modifier(ReadableContentMargins())
    }
}

private struct ReadableContentMargins: ViewModifier {
    private static let maxWidth: CGFloat = 700
    /// Below this the system's own margins are wider and must stay.
    private static let minMargin: CGFloat = 20

    @State private var width: CGFloat = 0

    private var margin: CGFloat? {
        let margin = (width - Self.maxWidth) / 2
        return margin > Self.minMargin ? margin : nil
    }

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .contentMargins(.horizontal, margin, for: .scrollContent)
    }
}

#Preview(traits: .landscapeLeft) {
    List(ThreatLevel.allCases, id: \.self) { Text($0.title) }
        .readableContentMargins()
}
