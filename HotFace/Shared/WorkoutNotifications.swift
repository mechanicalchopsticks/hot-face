import Foundation
import TrainingAdapters
import TrainingApplication
import UserNotifications

extension WorkoutTimingCue.Kind {
    var notificationTitle: LocalizedStringResource {
        switch self {
        case .holdStarted: "Hold started"
        case .lastHoldStarted: "Last hold"
        case .holdEnded: "Hold complete"
        case .sideCompleted: "Hold complete"
        case .setCompleted: "Hold complete"
        case .lastSetCompleted: "Hold complete"
        case .restCompleted: "Rest complete · Next set ready"
        }
    }

    func countdownSound(secondsBeforeEnd: Int) -> String {
        let phase: String
        switch self {
        case .holdStarted, .lastHoldStarted: phase = "preparation"
        case .restCompleted: phase = "rest"
        default: phase = "achievement"
        }
        return "\(phase)-\(secondsBeforeEnd).wav"
    }
}

@MainActor
protocol WorkoutNotificationScheduling {
    func requestSounds() async throws
    func update(for workout: OpenWorkout?, scheduled: Set<Date>) async throws -> (canRequest: Bool, unavailable: Bool)
}

@MainActor
final class WorkoutNotifications: WorkoutNotificationScheduling {
    private let center = UNUserNotificationCenter.current()
    private var deliveredCueCleanup: Task<Void, Never>?

    func requestSounds() async throws {
        if await center.notificationSettings().authorizationStatus == .notDetermined {
            _ = try await center.requestAuthorization(options: [.alert, .sound])
        }
    }

    private func notification(for cue: WorkoutTimingCue, soundEnabled: Bool) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        if cue.showsNotification { content.title = String(localized: cue.kind.notificationTitle) }
        if soundEnabled {
            content.sound = UNNotificationSound(
                named: .init(rawValue: cue.kind.countdownSound(secondsBeforeEnd: cue.secondsBeforeEnd)))
        }
        content.threadIdentifier = WorkoutNotificationPlan.prefix
        content.userInfo = [
            "workoutCue": cue.kind.rawValue, "beat": cue.secondsBeforeEnd, "visible": cue.showsNotification,
        ]
        return content
    }

    func update(for workout: OpenWorkout?, scheduled: Set<Date>) async throws -> (canRequest: Bool, unavailable: Bool) {
        let settings = await center.notificationSettings()
        let allowed = settings.authorizationStatus == .authorized && settings.soundSetting == .enabled
        let canRequest = workout != nil && settings.authorizationStatus == .notDetermined
        let requests = await center.pendingNotificationRequests()
        let pending = Dictionary(
            uniqueKeysWithValues: requests.map { request in
                let deadline = request.content.userInfo["deadline"] as? Double
                return (request.identifier, deadline.map(Date.init(timeIntervalSinceReferenceDate:)) ?? .distantFuture)
            })
        let plan = WorkoutNotificationPlan(
            sessionID: workout?.id, cues: workout?.countdownCues ?? [],
            audio: scheduled, authorized: settings.authorizationStatus == .authorized, soundEnabled: allowed,
            pending: pending, now: .now)
        defer { scheduleDeliveredCueCleanup(at: plan.deadlines) }
        center.removePendingNotificationRequests(withIdentifiers: plan.cancel)
        for request in plan.add {
            let cue = request.cue
            let interval = cue.date.timeIntervalSinceNow
            guard interval > 0 else { continue }
            let content = notification(for: cue, soundEnabled: request.sound)
            content.userInfo["deadline"] = cue.date.timeIntervalSinceReferenceDate
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            try await center.add(.init(identifier: request.id, content: content, trigger: trigger))
        }
        return (canRequest, workout != nil && !allowed && !canRequest)
    }

    private func scheduleDeliveredCueCleanup(at cueDates: [Date]) {
        deliveredCueCleanup?.cancel()
        deliveredCueCleanup = Task {
            await keepLatestDeliveredCue()
            // iOS may still be presenting a cue when its timer or Lock Screen action returns.
            for date in [.now] + cueDates.sorted() {
                do {
                    try await Task.sleep(for: .seconds(max(0, date.addingTimeInterval(1).timeIntervalSinceNow)))
                } catch { return }
                await keepLatestDeliveredCue()
            }
        }
    }

    private func keepLatestDeliveredCue() async {
        let cues = await center.deliveredNotifications().filter {
            $0.request.content.threadIdentifier == WorkoutNotificationPlan.prefix
        }
        guard !Task.isCancelled else { return }
        // A sound-only beat must never displace the last visible expiry alert.
        let latest = cues.filter { $0.request.content.userInfo["visible"] as? Bool != false }
            .max { ($0.date, $0.request.identifier) < ($1.date, $1.request.identifier) }
        let obsolete = cues.map(\.request.identifier).filter { $0 != latest?.request.identifier }
        if !obsolete.isEmpty { center.removeDeliveredNotifications(withIdentifiers: obsolete) }
    }
}
