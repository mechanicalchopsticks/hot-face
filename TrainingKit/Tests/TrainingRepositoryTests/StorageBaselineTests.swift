import Foundation
import Testing
import TrainingRepositories

struct StorageBaselineTests {
    private func withStore(_ data: Data, test: (URL, CoordinatedModelStore) throws -> Void) throws {
        let files = FileManager.default
        let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: directory) }
        let url = directory.appendingPathComponent("training.store")
        try data.write(to: url)
        try test(url, CoordinatedModelStore(trainingDirectory: directory))
    }

    @Test func unreadableStoreRemainsIntact() throws {
        let original = Data("Unreadable training data".utf8)
        try withStore(original) { url, store in
            #expect(throws: (any Error).self) { try store.gymCatalog() }
            let remaining = try Data(contentsOf: url)
            #expect(remaining == original)
        }
    }

    @Test func frozenDevelopmentStoreRetainsSelectionAndEmptyInventory() throws {
        let fixture = try #require(
            Bundle.module.url(forResource: "development-v5", withExtension: "store", subdirectory: "Fixtures"))
        try withStore(Data(contentsOf: fixture)) { _, store in
            let catalog = try store.gymCatalog()
            let gym = try #require(catalog.gyms.first)
            #expect(catalog.gyms.count == 1)
            #expect(gym.name == "Frozen V5")
            #expect(catalog.activeGymID == gym.id)
            #expect(gym.inventory.plates.isEmpty)
            #expect(!gym.inventory.dumbbells.isEmpty)
        }
    }
}
