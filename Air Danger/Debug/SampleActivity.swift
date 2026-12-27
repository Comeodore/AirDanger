#if DEBUG
import ActivityKit
import Foundation
import os

enum SampleActivity {
    enum State: String {
        case launch, warning, clear, ended, stale
    }

    private static let logger = Logger(subsystem: "comeodore.airdanger", category: "debug")

    static func start(_ state: State) {
        let content = contentState(for: state, now: Date.now.timeIntervalSince1970)
        do {
            let activity = try Activity.request(
                attributes: ThreatActivityAttributes(episode: 0),
                content: ActivityContent(state: content, staleDate: nil)
            )
            if state == .stale {
                Task { await makeStale(activity) }
            }
        } catch {
            logger.error("sample activity failed: \(error)")
        }
    }

    /// iOS never shows an activity that is stale from the start, so it goes stale once shown.
    private static func makeStale(_ activity: Activity<ThreatActivityAttributes>) async {
        try? await Task.sleep(for: .seconds(2))
        await activity.update(ActivityContent(state: activity.content.state, staleDate: .now))
    }

    static func endAll() async {
        for activity in Activity<ThreatActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    private static var seenIDs: Set<String> = []

    /// The simulator does not deliver the URL of a tapped Live Activity: the next activation counts as the tap.
    static func consumeSimulatorTap() -> Bool {
        #if targetEnvironment(simulator)
        guard let activity = Activity<ThreatActivityAttributes>.activities.first(
            where: { $0.activityState == .active }
        ) else { return false }
        return seenIDs.insert(activity.id).inserted
        #else
        return false
        #endif
    }

    private static func contentState(for state: State, now: Double) -> ThreatActivityAttributes.ContentState {
        switch state {
        case .stale:
            .init(state: "active", type: "irbm", severity: "inbound",
                  text: "🚀 Зафіксовано пуск МБР з полігону Капустин Яр. Ціль може досягти столиці за кілька хвилин.",
                  count: 12, startedAt: now - 3725, escalatedAt: now - 700, lastAt: now - 600)
        case .launch:
            .init(state: "active", type: "ballistic", severity: "inbound",
                  text: "🚀 Швидкісна ціль на Київ з півночі.",
                  count: 3, startedAt: now - 132, escalatedAt: now - 41, lastAt: now - 41)
        case .warning:
            .init(state: "active", type: "ballistic", severity: "warning",
                  text: "⚠️ Загроза застосування балістичного озброєння з північного сходу.",
                  count: 1, startedAt: now - 95, escalatedAt: nil, lastAt: now - 95)
        case .clear:
            .init(state: "clear", type: "ballistic", severity: "clear",
                  text: "Відбій загрози застосування балістичного озброєння.",
                  count: 5, startedAt: now - 24 * 60, escalatedAt: now - 19 * 60, lastAt: now)
        case .ended:
            .init(state: "ended", type: "ballistic", severity: "warning",
                  text: "Загроза балістики з півдня.",
                  count: 2, startedAt: now - 45 * 60, escalatedAt: nil, lastAt: now - 30 * 60)
        }
    }
}
#endif
