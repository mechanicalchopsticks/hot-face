import Foundation
import Testing
import TrainingAdapters
import TrainingDomain

@testable import TrainingApplication

@MainActor
private final class Publisher: WorkoutActivityPublishing {
    var activeCards: [UUID] = []
    var ended: [UUID] = []
    var updated: [UUID] = []
    var allowed = true
    func sessionID(of card: UUID) -> UUID { card }
    func end(_ card: UUID) async {
        ended.append(card)
        activeCards.removeAll { $0 == card }
    }
    func update(_ card: UUID, state: WorkoutActivityState) async { updated.append(card) }
    func request(_ id: UUID, state: WorkoutActivityState) throws {
        guard allowed else { throw CocoaError(.fileWriteNoPermission) }
        activeCards.append(id)
    }
}

@MainActor
private final class Health: HealthWorkoutSession {
    var authorized = true
    var active = false
    var starts: [UUID] = []
    var ends = 0
    func authorize() async throws -> Bool { authorized }
    func start(_ id: UUID) throws {
        active = true
        starts.append(id)
    }
    func end() {
        active = false
        ends += 1
    }
}

@MainActor
struct WorkoutIntegrationTests {
    @Test func deniedPublicationCanRetryAndRepeatedShowAndHideAreSafe() async throws {
        let publisher = Publisher()
        let id = UUID()
        let day = RoutineDay(name: "Day", exercises: [.init(name: "Row", sets: 2, segments: [.repetitions(8)])])
        let prescription = SessionPrescription(
            gymID: UUID(), gymName: "Gym", routineID: UUID(), routineRevision: 1,
            plan: RoutinePlan(name: "Plan", days: [day]), day: day, equipment: [])
        let workout = try OpenWorkout(
            id: id, prescription: prescription, skipped: [], performedNumbers: [:],
            last: nil, at: Date(timeIntervalSinceReferenceDate: 100))
        publisher.allowed = false
        await #expect(throws: CocoaError.self) { try await publisher.publish(workout, start: id, hide: nil) }
        publisher.allowed = true
        for _ in 0..<2 {
            #expect(try await publisher.publish(workout, start: id, hide: nil) == id)
        }
        #expect(publisher.activeCards == [id])
        #expect(publisher.updated == [id])
        for _ in 0..<2 {
            #expect(try await publisher.publish(workout, start: nil, hide: id) == nil)
        }
        #expect(publisher.ended == [id])
        #expect(publisher.activeCards.isEmpty)
    }

    @Test func healthDenialRetryAndStalePublication() async {
        let session = Health()
        let id = UUID()
        var current: UUID? = id
        let health = HealthWorkoutLifecycle(session: session) { current }
        session.authorized = false
        await health.begin(id)?.value
        #expect(health.status == .denied)
        #expect(session.starts.isEmpty)
        session.authorized = true
        health.begin(id)
        await health.begin(id)?.value
        health.didStart()
        await health.begin(id)?.value
        health.reconcile(nil)
        health.end(UUID())
        #expect(health.status == .running)
        #expect(session.starts == [id])
        current = nil
        health.reconcile(nil)
        health.end(id)
        #expect(session.ends == 1)
        #expect(health.status == .idle)
    }

    @Test func closingBeforeStartupPreventsLateStart() async {
        let session = Health()
        let id = UUID()
        let health = HealthWorkoutLifecycle(session: session) { id }
        let start = health.begin(id)
        health.end(id)
        await start?.value
        #expect(session.starts.isEmpty)
        #expect(health.status == .idle)
    }

    @Test func startupWaitsForRecoveryAndReusesMatchingSession() async {
        let session = Health()
        let id = UUID()
        let health = HealthWorkoutLifecycle(session: session) { id }
        health.recover(id) { session.active = true }
        await health.begin(id)?.value
        #expect(health.status == .running)
        #expect(session.starts.isEmpty)
        #expect(session.ends == 0)
    }
}
