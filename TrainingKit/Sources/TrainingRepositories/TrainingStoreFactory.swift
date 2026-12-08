import Foundation

/// Resolve the shared container on each attempt so a failed open can be retried.
public struct TrainingStoreFactory {
    private let applicationSupport: () throws -> URL
    private let testStoreID: UUID?

    public init(applicationSupport: @escaping () throws -> URL, testStoreID: UUID? = nil) {
        self.applicationSupport = applicationSupport
        self.testStoreID = testStoreID
    }

    public func open() throws -> CoordinatedModelStore {
        let root = try applicationSupport()
        let directory: URL
        if let testStoreID {
            directory = root.appendingPathComponent("UITestStores", isDirectory: true)
                .appendingPathComponent(testStoreID.uuidString, isDirectory: true)
        } else {
            directory = root.appendingPathComponent("Training", isDirectory: true)
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return CoordinatedModelStore(trainingDirectory: directory)
    }
}
