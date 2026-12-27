import SwiftUI

struct ShieldShape: Shape {
    static let grid = CGSize(width: 24, height: 28)

    var isRightHalf = false

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 12, y: 1.2))
        path.addLine(to: CGPoint(x: 22, y: 5.1))
        path.addLine(to: CGPoint(x: 22, y: 13.5))
        path.addCurve(
            to: CGPoint(x: 12, y: 26.8),
            control1: CGPoint(x: 22, y: 20.1),
            control2: CGPoint(x: 17.7, y: 24.8)
        )
        if !isRightHalf {
            path.addCurve(
                to: CGPoint(x: 2, y: 13.5),
                control1: CGPoint(x: 6.3, y: 24.8),
                control2: CGPoint(x: 2, y: 20.1)
            )
            path.addLine(to: CGPoint(x: 2, y: 5.1))
        }
        path.closeSubpath()
        return path.applying(
            CGAffineTransform(translationX: rect.minX, y: rect.minY)
                .scaledBy(x: rect.width / Self.grid.width, y: rect.height / Self.grid.height)
        )
    }
}
