import Foundation
import TrainingApplication
import TrainingDomain

@MainActor
public final class ForegroundCueScheduler {
    private let clock: any WorkoutClock
    private let wait: (TimeInterval) async throws -> Void
    private var playback: Task<Void, Never>?
    private var queue = ForegroundWorkoutCues()

    public init(clock: any WorkoutClock, wait: @escaping (TimeInterval) async throws -> Void) {
        self.clock = clock
        self.wait = wait
    }

    @discardableResult
    public func schedule(
        _ cues: [WorkoutTimingCue], systemPlaysExpiry: @escaping () async -> Bool,
        duckScheduled: @escaping (WorkoutTimingCue) async -> Bool, play: @escaping (WorkoutTimingCue) -> Void
    ) -> Task<Void, Never> {
        playback?.cancel()
        queue.update(cues, at: clock.now)
        let task = Task {
            guard !Task.isCancelled, queue.nextDate != nil else { return }
            let systemSound = await systemPlaysExpiry()
            while !Task.isCancelled, let deadline = queue.nextDate {
                do { try await wait(max(0, deadline.timeIntervalSince(clock.now))) } catch { return }
                guard !Task.isCancelled else { return }
                guard let cue = queue.takeDue(at: clock.now) else { continue }
                if await duckScheduled(cue) { continue }
                if cue.showsNotification && systemSound { continue }
                // A refresh can replace the queue while ducking. This task already owns the due beat.
                play(cue)
            }
        }
        playback = task
        return task
    }
}

public struct WorkoutNotificationPlan {
    public static let prefix = "workout-session."
    public struct Request {
        public let id: String
        public let cue: WorkoutTimingCue
        public let sound: Bool
    }

    public let cancel: [String]
    public let add: [Request]
    public let deadlines: [Date]

    public init(
        sessionID: UUID?, cues: [WorkoutTimingCue], audio: Set<Date>, authorized: Bool,
        soundEnabled: Bool, pending: [String: Date], now: Date
    ) {
        var desired: [String: Request] = [:]
        if authorized, let sessionID {
            for cue in cues where cue.date > now && cue.showsNotification {
                let sound = soundEnabled && !audio.contains(cue.date)
                let id =
                    "\(Self.prefix)\(sessionID).\(cue.kind.rawValue).\(cue.secondsBeforeEnd).\(sound).\(cue.date.timeIntervalSinceReferenceDate)"
                desired[id] = Request(id: id, cue: cue, sound: sound)
            }
        }
        // Leave an expiring request alone while iOS delivers it.
        cancel = pending.compactMap { id, deadline in
            id.hasPrefix(Self.prefix) && desired[id] == nil && deadline > now ? id : nil
        }
        add = desired.values.filter { pending[$0.id] == nil }.sorted { $0.cue.date < $1.cue.date }
        deadlines = desired.values.map(\.cue.date)
    }
}
