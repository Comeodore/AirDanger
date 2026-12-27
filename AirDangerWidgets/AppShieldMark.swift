import SwiftUI

struct AppShieldMark: View {
    var body: some View {
        ZStack {
            ShieldShape()
                .fill(Color(red: 0.04, green: 0.52, blue: 1))
            ShieldShape(isRightHalf: true)
                .fill(Color(red: 0.03, green: 0.41, blue: 0.8))
        }
        .aspectRatio(ShieldShape.grid.width / ShieldShape.grid.height, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
