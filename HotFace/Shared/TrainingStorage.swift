import Foundation
import TrainingAdapters
import TrainingApplication
import TrainingDomain
import TrainingRepositories

enum TrainingStorage {
    static func applicationSupportDirectory() throws -> URL {
        guard
            let group = FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: "group.ejemplo.entrenamiento.prueba")
        else { throw CocoaError(.fileNoSuchFile) }
        return group.appendingPathComponent("Library/Application Support", isDirectory: true)
    }

    static var testStoreID: UUID? {
        #if targetEnvironment(simulator)
            ProcessInfo.processInfo.environment["HOTFACE_UI_TEST_STORE_ID"].flatMap(
                UUID.init(uuidString:))
        #else
            nil
        #endif
    }

    static func storeFactory() -> TrainingStoreFactory {
        return TrainingStoreFactory(applicationSupport: applicationSupportDirectory, testStoreID: testStoreID)
    }
}

struct TrainingDependencies {
    let clock: any WorkoutClock
    let openStore: () throws -> CoordinatedModelStore

    let gymCatalog: GymCatalogOperations

    static func live() -> Self {
        let factory = TrainingStorage.storeFactory()
        let catalog = GymCatalogOperations(
            lookup: {
                guard let url = Bundle.main.url(forResource: "GymProfiles", withExtension: "json") else {
                    throw CocoaError(.fileNoSuchFile)
                }
                return try GymCatalogProfile.decodeProfiles(from: Data(contentsOf: url))
            }, open: { try factory.open() })
        return Self(clock: SystemWorkoutClock(), openStore: factory.open, gymCatalog: catalog)
    }

    func routineNamingDate() -> Date {
        #if targetEnvironment(simulator)
            if TrainingStorage.testStoreID != nil,
                let timestamp = ProcessInfo.processInfo.environment["HOTFACE_UI_TEST_ROUTINE_DATE"],
                let date = try? Date(timestamp, strategy: .iso8601)
            {
                return date
            }
        #endif
        return clock.now
    }

    var notes: NoteOperations {
        NoteOperations(clock: clock, open: { try openStore() })
    }

    var history: HistoryOperations {
        HistoryOperations(open: { try openStore() })
    }

    var gyms: GymOperations {
        GymOperations(catalogOperations: gymCatalog, open: { try openStore() })
    }

    var routines: RoutineOperations {
        RoutineOperations(clock: clock, open: { try openStore() })
    }

    var workouts: WorkoutOperations {
        WorkoutOperations(clock: clock, open: { try openStore() })
    }
}
