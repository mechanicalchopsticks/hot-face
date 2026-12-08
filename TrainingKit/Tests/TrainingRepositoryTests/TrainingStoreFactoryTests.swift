import Foundation
import Testing

@testable import TrainingRepositories

struct TrainingStoreFactoryTests {
    @Test func independentFactoriesShareTheProductionStoreAndLock() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let app = TrainingStoreFactory(applicationSupport: { root })
        let intent = TrainingStoreFactory(applicationSupport: { root })
        let appStore = try app.open()
        let gymID = try #require(try appStore.createGym(name: "Shared").activeGymID)
        let intentStore = try intent.open()
        #expect(appStore.lockURL == root.appendingPathComponent("Training/training.lock"))
        #expect(intentStore.lockURL == appStore.lockURL)
        #expect(try intentStore.gymCatalog().activeGymID == gymID)
    }

    @Test func testIdentifiersSurviveRelaunchAndStayIsolated() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        func factory(_ id: UUID?) -> TrainingStoreFactory {
            TrainingStoreFactory(applicationSupport: { root }, testStoreID: id)
        }
        let id = UUID()
        let gymID = try #require(try factory(id).open().createGym(name: "Test").activeGymID)
        #expect(try factory(id).open().gymCatalog().activeGymID == gymID)
        #expect(try factory(UUID()).open().gymCatalog().gyms.isEmpty)
        #expect(try factory(nil).open().gymCatalog().gyms.isEmpty)
    }
}
