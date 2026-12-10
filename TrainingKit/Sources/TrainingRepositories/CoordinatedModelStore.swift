import Foundation
import SwiftData

public struct CoordinatedModelStore {
    private let schema: Schema
    private let storeURL: URL
    let lockURL: URL
    var saveSession: @Sendable (ModelContext) throws -> Void = { try $0.save() }
    #if HOTFACE_STORAGE_TIMING
        // Enabled only for the instrumented Release benchmark. Report after releasing the file lock.
        var recordTiming: (@Sendable (Duration, Duration, Duration) -> Void)?
    #endif

    public init(trainingDirectory: URL) {
        self.init(
            schema: Schema(versionedSchema: TrainingSchemaV1.self),
            storeURL: trainingDirectory.appendingPathComponent("training.store"),
            lockURL: trainingDirectory.appendingPathComponent("training.lock"))
    }

    public init(model: any PersistentModel.Type, storeURL: URL, lockURL: URL) {
        self.init(schema: Schema([model]), storeURL: storeURL, lockURL: lockURL)
    }

    public init(schema: Schema, storeURL: URL, lockURL: URL) {
        self.schema = schema
        self.storeURL = storeURL
        self.lockURL = lockURL
    }

    public func withContext<T>(_ operation: (ModelContext) throws -> T) throws -> T {
        // Coordinate the whole read/check/save, including first-time store creation.
        // All processes use the same lock URL and open a fresh context inside it.
        var result: Result<T, Error>?
        var coordinationError: NSError?
        #if HOTFACE_STORAGE_TIMING
            let requested = ContinuousClock.now
            var timing: (Duration, Duration, Duration)?
        #endif
        NSFileCoordinator().coordinate(writingItemAt: lockURL, options: [], error: &coordinationError) { _ in
            result = Result {
                #if HOTFACE_STORAGE_TIMING
                    let acquired = ContinuousClock.now
                #endif
                let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
                let container = try ModelContainer(for: schema, configurations: [configuration])
                #if HOTFACE_STORAGE_TIMING
                    let opened = ContinuousClock.now
                    defer {
                        timing = (
                            requested.duration(to: acquired), acquired.duration(to: opened), opened.duration(to: .now)
                        )
                    }
                #endif
                return try operation(ModelContext(container))
            }
        }
        #if HOTFACE_STORAGE_TIMING
            if let (wait, container, operation) = timing { recordTiming?(wait, container, operation) }
        #endif
        if let coordinationError { throw coordinationError }
        guard let result else { throw CocoaError(.fileWriteUnknown) }
        return try result.get()
    }
}
