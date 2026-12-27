import SwiftUI

enum Motion {
    static let layout = Animation.smooth(duration: 0.35)
    static let tap = Animation.snappy(duration: 0.25)
    static let fade = Animation.easeOut(duration: 0.2)
}

extension View {
    func motion(_ animation: Animation, value: some Equatable) -> some View {
        modifier(MotionModifier(animation: animation, value: value))
    }
}

private struct MotionModifier<Value: Equatable>: ViewModifier {
    let animation: Animation
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? Motion.fade : animation, value: value)
    }
}

#Preview {
    @Previewable @State var expanded = false
    VStack {
        Button(String("Toggle")) { expanded.toggle() }
        if expanded {
            Image(systemName: ThreatLevel.launch.symbol)
                .transition(.opacity)
        }
    }
    .motion(Motion.layout, value: expanded)
}
