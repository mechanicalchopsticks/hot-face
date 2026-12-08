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

    static func storeFactory() -> TrainingStoreFactory {
        #if targetEnvironment(simulator)
            let testStoreID = ProcessInfo.processInfo.environment["HOTFACE_UI_TEST_STORE_ID"].flatMap(
                UUID.init(uuidString:))
        #else
            let testStoreID: UUID? = nil
        #endif
        return TrainingStoreFactory(applicationSupport: applicationSupportDirectory, testStoreID: testStoreID)
    }

    static func openStore() throws -> CoordinatedModelStore {
        try storeFactory().open()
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

    var openWorkout: OpenWorkoutQuery {
        OpenWorkoutQuery(clock: clock, openReader: { try openStore() })
    }
}
