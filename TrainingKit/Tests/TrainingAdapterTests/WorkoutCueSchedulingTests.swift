import Foundation
import Testing
import TrainingAdapters
import TrainingDomain

@testable import TrainingApplication

private final class Clock: WorkoutClock, @unchecked Sendable {
    private let lock = NSLock()
    private var date = Date(timeIntervalSinceReferenceDate: 100)
    var now: Date { lock.withLock { date } }
    func advance(_ seconds: TimeInterval) { lock.withLock { date.addTimeInterval(seconds) } }
}

@MainActor
struct WorkoutCueSchedulingTests {
    @Test func replacedScheduleCannotPlayAndExpiredBeatsStaySilent() async {
        let clock = Clock()
        let scheduler = ForegroundCueScheduler(clock: clock) { clock.advance($0 + 1) }
        let beat = WorkoutTimingCue(date: clock.now.addingTimeInterval(2), kind: .holdStarted, secondsBeforeEnd: 1)
        var played: [WorkoutTimingCue] = []
        func schedule(_ cues: [WorkoutTimingCue]) -> Task<Void, Never> {
            scheduler.schedule(
                cues, systemPlaysExpiry: { false }, duckScheduled: { _ in false }, play: { played.append($0) })
        }
        let first = schedule([beat])
        await schedule([]).value
        await first.value
        #expect(first.isCancelled)
        #expect(played.isEmpty)
        await schedule([beat]).value
        #expect(played.isEmpty)
    }

    @Test func foregroundOnlyPlaysUnclaimedBeatsOnce() async {
        let clock = Clock()
        let scheduler = ForegroundCueScheduler(clock: clock) { clock.advance($0) }
        let cues = (0...2).reversed().map {
            WorkoutTimingCue(
                date: clock.now.addingTimeInterval(Double(3 - $0)), kind: .restCompleted, secondsBeforeEnd: $0)
        }
        var played: [WorkoutTimingCue] = []
        for _ in 0..<2 {
            await scheduler.schedule(
                cues, systemPlaysExpiry: { true }, duckScheduled: { $0 == cues[0] }, play: { played.append($0) }
            ).value
        }
        #expect(played == [cues[1]])
    }

    @Test func notificationsReplaceAudioFallbackAndCancelOnlyFutureWorkoutRequests() throws {
        let now = Date(timeIntervalSinceReferenceDate: 100)
        let id = UUID()
        let expiry = WorkoutTimingCue(date: now.addingTimeInterval(2), kind: .restCompleted)
        let cues = [
            WorkoutTimingCue(date: now, kind: .setCompleted),
            WorkoutTimingCue(date: now.addingTimeInterval(1), kind: .restCompleted, secondsBeforeEnd: 1), expiry,
        ]
        func plan(_ audio: Set<Date>, _ pending: [String: Date], allowed: Bool = true) -> WorkoutNotificationPlan {
            WorkoutNotificationPlan(
                sessionID: id, cues: cues, audio: audio, authorized: allowed,
                soundEnabled: true, pending: pending, now: now)
        }
        let first = plan([], [:])
        #expect(first.add.count == 1)
        let fallback = try #require(first.add.first)
        #expect(fallback.sound)
        let pending = [fallback.id: expiry.date, "other": expiry.date, "workout-session.due": now]
        #expect(plan([], pending).add.isEmpty)
        let replaced = plan([expiry.date], pending)
        #expect(replaced.cancel == [fallback.id])
        #expect(replaced.add.map(\.sound) == [false])
        let denied = plan([], pending, allowed: false)
        #expect(denied.cancel == [fallback.id])
        #expect(denied.add.isEmpty)
    }
}
