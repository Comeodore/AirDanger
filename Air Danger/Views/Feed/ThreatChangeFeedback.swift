import SwiftUI

extension View {
    func answersThreatChanges(_ status: ThreatStatus) -> some View {
        modifier(ThreatChangeFeedback(status: status))
    }
}

private struct ThreatChangeFeedback: ViewModifier {
    let status: ThreatStatus

    func body(content: Content) -> some View {
        content
            .sensoryFeedback(trigger: status.kind) { _, kind in
                switch kind {
                case .launch, .warning: .warning
                case .allClear: .success
                case .quiet: nil
                }
            }
            .onChange(of: status.kind) { announce() }
    }

    private func announce() {
        guard let level = status.kind.level, let alert = status.latestAlert else { return }
        var announcement = AttributedString("\(level.title)\n\(alert.displayText)")
        announcement.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(announcement).post()
    }
}
