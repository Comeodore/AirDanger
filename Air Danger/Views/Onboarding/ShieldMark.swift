import SwiftUI

struct ShieldMark: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasAppeared = false

    var body: some View {
        ZStack {
            ShieldShape()
                .fill(Color.accentColor)
            ShieldShape(isRightHalf: true)
                .fill(.black.opacity(0.2))
        }
        .frame(width: 76, height: 88)
        .scaleEffect(hasAppeared || reduceMotion ? 1 : 0.92)
        .opacity(hasAppeared ? 1 : 0)
        .motion(Motion.layout, value: hasAppeared)
        .onAppear { hasAppeared = true }
        .accessibilityHidden(true)
    }
}

#Preview {
    ShieldMark()
}
