protocol ThreatAPI {
    func register(_ registration: DeviceRegistration) async throws
    func updateDevice(_ prefs: DevicePrefs, token: String) async throws
    func sendTestPush(token: String) async throws
    func alerts(limit: Int, before: Int?) async throws -> [ThreatAlert]
    func sendFeedback(_ mark: FeedbackMark) async throws
    func withdrawFeedback(alertId: Int, token: String) async throws
}
