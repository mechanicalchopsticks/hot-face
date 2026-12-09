import TrainingPresentation

extension TrainingDependencies {
    @MainActor
    func presentation(audio: HoldAudioDelegate) -> WorkoutPresentation {
        WorkoutPresentation(operations: workouts, clock: clock, open: openStore) { effect in
            switch effect {
            case .schedule(let cues): audio.schedule(cues)
            case .refresh(let id): SessionActivityController.shared.refresh(startFor: id)
            case .showActivity(let id): Task { await SessionActivityController.shared.show(id) }
            case .republish(let id): SessionActivityController.shared.republish(id)
            case .requestSounds: Task { await SessionActivityController.shared.requestSounds() }
            case .beginHealth(let id): HealthWorkoutController.shared.begin(id)
            case .hide(let id):
                if HealthWorkoutController.shared.workoutID == id { HealthWorkoutController.shared.end() }
                SessionActivityController.shared.refresh(hideFor: id)
            }
        }
    }
}
