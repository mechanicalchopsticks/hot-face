import ActivityKit
import AppIntents
import Foundation
import TrainingAdapters
import TrainingApplication
import TrainingDomain

struct SessionActivity: ActivityAttributes {
    let sessionID: UUID

    typealias SetInfo = WorkoutActivityState.SetInfo
    typealias ContentState = WorkoutActivityState
}

enum SessionActivityError: LocalizedError {
    case unavailable, stale
    var errorDescription: String? {
        switch self {
        case .unavailable: String(localized: "Lock Screen controls are unavailable.")
        case .stale: String(localized: "Open HotFace to check the current set.")
        }
    }
}

struct SessionControlIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Control workout"
    static var isDiscoverable: Bool = false
    @Parameter(title: "Activity") var activityID: String
    @Parameter(title: "Exercise") var exerciseID: String
    @Parameter(title: "Set") var number: Int
    @Parameter(title: "Revision") var revision: Int?
    @Parameter(title: "Action") var action: String

    init() {}

    init(_ action: WorkoutAction, activityID: String, set: SessionActivity.SetInfo, revision: Int?) {
        self.action = action.rawValue
        self.activityID = activityID
        exerciseID = set.id.uuidString
        number = set.number
        self.revision = revision
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard ActivityAuthorizationInfo().areActivitiesEnabled,
            let activity = Activity<SessionActivity>.activities.first(where: { $0.id == activityID }),
            activity.activityState == .active || activity.activityState == .stale,
            let id = UUID(uuidString: exerciseID), let action = WorkoutAction(rawValue: action)
        else { throw SessionActivityError.stale }
        let applied = await TrainingDependencies.live().workouts.performControl(
            sessionID: activity.attributes.sessionID, exerciseID: id, number: number, revision: revision,
            action: action,
            refresh: { await SessionActivityController.shared.refresh().value },
            wait: { try? await Task.sleep(for: .seconds($0)) })
        guard applied else { throw SessionActivityError.stale }
        NotificationCenter.default.post(name: .workoutControlPerformed, object: nil)
        return .result()
    }
}

extension Notification.Name {
    static let workoutControlPerformed = Self("workoutControlPerformed")
}

private struct LiveWorkoutPublisher: WorkoutActivityPublishing {
    typealias Card = Activity<SessionActivity>
    var activeCards: [Card] {
        Card.activities.filter { $0.activityState == .active || $0.activityState == .stale }
    }

    func sessionID(of card: Card) -> UUID { card.attributes.sessionID }
    func end(_ card: Card) async { await card.end(nil, dismissalPolicy: .immediate) }
    func update(_ card: Card, state: WorkoutActivityState) async {
        await card.update(ActivityContent(state: state, staleDate: state.boundary))
    }
    func request(_ id: UUID, state: WorkoutActivityState) throws {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { throw SessionActivityError.unavailable }
        _ = try Card.request(
            attributes: SessionActivity(sessionID: id),
            content: ActivityContent(state: state, staleDate: state.boundary), pushType: nil)
    }
}

@MainActor @Observable
final class SessionActivityController {
    static let shared = SessionActivityController(
        loadWorkout: TrainingDependencies.live().workouts.load, publisher: LiveWorkoutPublisher(),
        notifications: WorkoutNotifications())
    private let loadWorkout: OpenWorkoutQuery
    private let publisher: any WorkoutActivityPublishing
    private let notifications: any WorkoutNotificationScheduling

    init(
        loadWorkout: OpenWorkoutQuery, publisher: any WorkoutActivityPublishing,
        notifications: any WorkoutNotificationScheduling
    ) {
        self.notifications = notifications
        self.publisher = publisher
        self.loadWorkout = loadWorkout
    }

    private(set) var controlsUnavailable = false
    private(set) var cuesUnavailable = false
    private(set) var canRequestSounds = false
    private(set) var showingSession: UUID?
    @ObservationIgnored var scheduleWorkoutAudio: (([WorkoutTimingCue]) async -> Set<Date>)?
    @ObservationIgnored var didPublishOpenWorkout: ((UUID?) -> Void)?
    private var updates: Task<Void, Never>?
    private var notificationUpdates: Task<Void, Never>?
    private var boundaryTask: Task<Void, Never>?

    func show(_ sessionID: UUID) async {
        await refresh(startFor: sessionID).value
        if canRequestSounds { await requestSounds() }
    }

    func republish(_ sessionID: UUID) {
        // An activity can still be registered when its card is missing from the Lock Screen.
        refresh(startFor: sessionID, hideFor: sessionID)
    }

    @discardableResult
    func refresh(startFor sessionID: UUID? = nil, hideFor dismissedID: UUID? = nil) -> Task<Void, Never> {
        // The first preparation tone is due after one second. A delayed Lock Screen publication
        // must not hold up this or the next command's notification requests.
        let previousNotifications = notificationUpdates
        let notifications = Task {
            await previousNotifications?.value
            do {
                let workout = try loadWorkout()
                let scheduled = await scheduleWorkoutAudio?(workout?.countdownCues ?? []) ?? []
                let status = try await self.notifications.update(for: workout, scheduled: scheduled)
                canRequestSounds = status.canRequest
                cuesUnavailable = status.unavailable
            } catch { cuesUnavailable = true }
        }
        notificationUpdates = notifications

        // Intents and foreground changes can overlap across awaits. Publish in commit order
        // and reread the store when a queued update starts.
        let previous = updates
        let task = Task {
            await previous?.value
            do {
                let workout = try loadWorkout()
                boundaryTask?.cancel()
                do {
                    showingSession = try await publisher.publish(workout, start: sessionID, hide: dismissedID)
                    if showingSession != nil || workout == nil { controlsUnavailable = false }
                } catch {
                    showingSession = nil
                    controlsUnavailable = true
                }
                if let date = workout?.nextBoundary {
                    boundaryTask = Task {
                        do { try await Task.sleep(for: .seconds(max(0, date.timeIntervalSinceNow))) } catch { return }
                        refresh()
                    }
                }
                await notifications.value
                didPublishOpenWorkout?(workout?.id)
            } catch {
                await notifications.value
                if sessionID != nil { controlsUnavailable = true }
            }
        }
        updates = task
        return task
    }

    func requestSounds() async {
        do { try await notifications.requestSounds() } catch { cuesUnavailable = true }
        await refresh().value
    }
}
