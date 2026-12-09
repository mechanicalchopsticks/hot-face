import Foundation
import Observation

@MainActor
public protocol HealthWorkoutSession: AnyObject {
    var authorized: Bool { get }
    var active: Bool { get }
    func authorize() async throws -> Bool
    func start(_ id: UUID) throws
    func end()
}

@MainActor @Observable
public final class HealthWorkoutLifecycle {
    public enum Status { case idle, starting, running, denied, unavailable }
    public private(set) var status = Status.idle
    public private(set) var workoutID: UUID?
    private let session: any HealthWorkoutSession
    private let openID: () throws -> UUID?
    private var startup: Task<Void, Never>?
    private var recovery: Task<Void, Never>?

    public init(session: any HealthWorkoutSession, openID: @escaping () throws -> UUID?) {
        self.session = session
        self.openID = openID
    }

    public func recover(_ id: UUID?, restore: @escaping @MainActor () async throws -> Void) {
        workoutID = id
        recovery = Task {
            defer { recovery = nil }
            do {
                try await restore()
                if let id, workoutID == id, session.active, (try? openID()) == id {
                    status = .running
                } else {
                    session.end()
                }
            } catch { status = .unavailable }
        }
    }

    @discardableResult
    public func begin(_ id: UUID) -> Task<Void, Never>? {
        if workoutID != id {
            if let workoutID { end(workoutID) }
            workoutID = id
        }
        if let startup { return startup }
        if session.active && session.authorized { return nil }
        if session.active { session.end() }
        status = .starting
        let task = Task {
            defer { if !Task.isCancelled { startup = nil } }
            await recovery?.value
            guard !Task.isCancelled, workoutID == id, !session.active else { return }
            do {
                let allowed = try await session.authorize()
                guard !Task.isCancelled, workoutID == id else { return }
                guard allowed else {
                    status = .denied
                    return
                }
                guard try openID() == id else {
                    end(id)
                    return
                }
                try session.start(id)
            } catch {
                if !Task.isCancelled && workoutID == id { status = .unavailable }
            }
        }
        startup = task
        return task
    }

    public func reconcile(_ publishedID: UUID?) {
        guard let workoutID, workoutID != publishedID else { return }
        // Publication may have suspended while a newer workout started.
        do { if try openID() != workoutID { end(workoutID) } } catch { return }
    }

    public func end(_ id: UUID) {
        guard workoutID == id else { return }
        startup?.cancel()
        startup = nil
        workoutID = nil
        session.end()
        status = .idle
    }

    public func didStart() { status = .running }

    public func didFail() {
        if let workoutID { end(workoutID) }
        status = .unavailable
    }
}
