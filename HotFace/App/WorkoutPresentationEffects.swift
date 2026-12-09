import TrainingAdapters
import TrainingApplication
import TrainingPresentation

extension TrainingDependencies {
    @MainActor
    func presentation(
        audio: @escaping ([WorkoutTimingCue]) -> Void, activity: SessionActivityController,
        health: HealthWorkoutLifecycle
    ) -> WorkoutPresentation {
        WorkoutPresentation(operations: workouts, clock: clock, open: openStore) { effect in
            switch effect {
            case .schedule(let cues): audio(cues)
            case .refresh(let id): activity.refresh(startFor: id)
            case .showActivity(let id): Task { await activity.show(id) }
            case .republish(let id): activity.republish(id)
            case .requestSounds: Task { await activity.requestSounds() }
            case .beginHealth(let id): health.begin(id)
            case .hide(let id):
                health.end(id)
                activity.refresh(hideFor: id)
            }
        }
    }
}
