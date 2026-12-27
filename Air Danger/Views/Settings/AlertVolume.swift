import Foundation

struct AlertVolume {
    private static let lowLimit = 0.3

    let value: Double

    var isLow: Bool { value < Self.lowLimit }

    var percent: String {
        value.formatted(
            .percent.precision(.fractionLength(0)).locale(AppLanguage.current.locale)
        )
    }
}
