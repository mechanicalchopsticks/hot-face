import TrainingDomain

public struct OpenWorkoutQuery {
    private let clock: any WorkoutClock
    private let openReader: () throws -> any OpenWorkoutReading

    public init(clock: any WorkoutClock, openReader: @escaping () throws -> any OpenWorkoutReading) {
        self.clock = clock
        self.openReader = openReader
    }

    public func callAsFunction() throws -> OpenWorkout? {
        try openReader().openWorkout(clock: clock)
    }
}
