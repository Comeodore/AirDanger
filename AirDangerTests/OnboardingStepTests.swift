import XCTest
@testable import AirDanger

final class OnboardingStepTests: XCTestCase {
    func testTheStepAfterTheAnswerExplainsWhatIsMissing() {
        let steps: [(NotificationAccess, OnboardingStep?)] = [
            (.full, nil),
            (.withoutCritical, .restricted(.criticalAlertsOff)),
            (.denied, .restricted(.notificationsOff)),
            (.undetermined, .restricted(.notificationsOff)),
        ]
        for (access, step) in steps {
            XCTAssertEqual(OnboardingStep(access: access), step, "\(access)")
        }
    }
}
