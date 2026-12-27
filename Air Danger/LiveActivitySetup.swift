import ActivityKit
import Foundation

extension AppModel {
    func watchLiveActivityTokens() {
        Task {
            if let current = Activity<ThreatActivityAttributes>.pushToStartToken {
                await storeLiveActivityToken(current.hexString, key: "laStartToken")
            }
            for await tokenData in Activity<ThreatActivityAttributes>.pushToStartTokenUpdates {
                await storeLiveActivityToken(tokenData.hexString, key: "laStartToken")
            }
        }
        Task {
            for activity in Activity<ThreatActivityAttributes>.activities {
                watchPushToken(of: activity)
            }
            for await activity in Activity<ThreatActivityAttributes>.activityUpdates {
                // The server may start one before it learns that notifications are off.
                if isMuted { await endUnwantedActivities() }
                watchPushToken(of: activity)
            }
        }
    }

    private func watchPushToken(of activity: Activity<ThreatActivityAttributes>) {
        Task {
            if let current = activity.pushToken {
                await storeLiveActivityToken(current.hexString, key: "laUpdateToken")
            }
            for await tokenData in activity.pushTokenUpdates {
                await storeLiveActivityToken(tokenData.hexString, key: "laUpdateToken")
            }
        }
    }

    func endUnwantedActivities() async {
        for activity in Activity<ThreatActivityAttributes>.activities where isUnwanted(activity) {
            await activity.end(activity.content, dismissalPolicy: .immediate)
        }
    }

    private func isUnwanted(_ activity: Activity<ThreatActivityAttributes>) -> Bool {
        isMuted || activity.content.state.isForgotten(activityState: activity.activityState, at: .now)
    }
}

extension ThreatActivityAttributes.ContentState {
    func isForgotten(activityState: ActivityState, at now: Date) -> Bool {
        let lastSignal = Date(timeIntervalSince1970: lastAt ?? startedAt)
        return [.active, .stale].contains(activityState)
            && state == "active"
            && now.timeIntervalSince(lastSignal) > ThreatStatus.signalLifetime
    }
}
