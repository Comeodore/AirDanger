import XCTest
@testable import AirDanger

final class SetupProblemTests: XCTestCase {
    func testThePermissionIsListedBeforeAFailedRegistration() {
        let setups: [(NotificationAccess, DeviceRegistrationState, [SetupProblem])] = [
            (.full, .registered, []),
            (.withoutCritical, .registered, [.notifications(.criticalAlertsOff)]),
            (.denied, .registered, [.notifications(.notificationsOff)]),
            (.undetermined, .registered, [.notifications(.notificationsOff)]),
            (.denied, .failed, [.notifications(.notificationsOff), .notRegistered]),
            (.full, .unknown, []),
        ]
        for (access, registration, problems) in setups {
            XCTAssertEqual(
                SetupProblem.all(access: access, registration: registration), problems, "\(access), \(registration)"
            )
        }
    }
}
