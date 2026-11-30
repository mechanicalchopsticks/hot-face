import Foundation
import SwiftData

public struct CoordinatedModelStore {
    private let schema: Schema
    private let storeURL: URL
    private let lockURL: URL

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
        try withStoreLock {
            let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
            let container = try ModelContainer(for: schema, configurations: [configuration])
            return try operation(ModelContext(container))
        }
    }

    func copyDatabase(to destination: URL) throws {
        try withStoreLock {
            // Open the current schema first, including for a previously empty store.
            let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
            _ = try ModelContainer(for: schema, configurations: [configuration])
            try SQLiteBackup.copy(from: storeURL, to: destination)
        }
    }

    func replaceDatabase(from replacement: URL, retaining previous: URL) throws {
        try withStoreLock {
            let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
            _ = try ModelContainer(for: schema, configurations: [configuration])
            try SQLiteBackup.copy(from: storeURL, to: previous)
            // SQLite commits the complete replacement as one transaction, including WAL handling.
            // A failed copy does not replace the existing database with a half-written file.
            try SQLiteBackup.copy(from: replacement, to: storeURL)
        }
    }

    private func withStoreLock<T>(_ operation: () throws -> T) throws -> T {
        var result: Result<T, Error>?
        var coordinationError: NSError?
        NSFileCoordinator().coordinate(writingItemAt: lockURL, options: [], error: &coordinationError) { _ in
            result = Result { try operation() }
        }
        if let coordinationError { throw coordinationError }
        guard let result else { throw CocoaError(.fileWriteUnknown) }
        return try result.get()
    }
}
