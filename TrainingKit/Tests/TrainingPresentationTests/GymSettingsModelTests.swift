import Foundation
import Testing
import TrainingApplication
import TrainingDomain
import TrainingPresentation
import TrainingRepositories

private struct GymClock: WorkoutClock { let now = Date(timeIntervalSinceReferenceDate: 10) }

@MainActor
private final class GymFixture {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    var store: CoordinatedModelStore { CoordinatedModelStore(trainingDirectory: directory) }
    var profile: GymCatalogProfile
    var model: GymSettingsModel {
        let catalog = GymCatalogOperations(lookup: { [self.profile] }, open: { self.store })
        return GymSettingsModel(operations: GymOperations(catalogOperations: catalog, open: { self.store }))
    }

    init() throws {
        let data = Data(
            """
            {"profiles":[{"id":"gym","name":"Gym","version":1,
            "inventories":{"plates":[],"fixedBars":[],"dumbbells":[{"unit":"kg","amount":5}]},
            "machines":[{"id":"curl","station":"15","name":"Curl","kind":"selectorizedMachine","unit":"kg","availableLoads":[5,10]}],
            "exercises":[],"photoImport":{"enabled":false}}]}
            """.utf8)
        profile = try #require(try GymCatalogProfile.decodeProfiles(from: data).first)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: directory) }

    func saveRoutine(in id: UUID, equipmentID: UUID? = nil) throws -> ManualRoutine {
        var exercise = ExercisePrescription(name: "Curl", sets: 1, segments: [.repetitions(8)])
        exercise.equipmentID = equipmentID
        var routine = ManualRoutine(gymID: id)
        routine.plan = RoutinePlan(name: "Plan", days: [RoutineDay(name: "Day", exercises: [exercise])])
        try store.saveRoutine(routine)
        return routine
    }

    func start(_ routine: ManualRoutine) throws -> UUID {
        let session = UUID()
        let action = SessionCommand.Action.start(
            routineID: routine.id, gymID: routine.gymID,
            dayID: routine.plan.days[0].id, cycleID: nil)
        _ = try store.apply(.init(sessionID: session, action: action), clock: GymClock())
        return session
    }
}

@MainActor
struct GymSettingsModelTests {
    @Test func manualEditingRemainsAvailableWhenTheBundleCannotBeRead() throws {
        let f = try GymFixture()
        let catalog = GymCatalogOperations(lookup: { throw CocoaError(.fileNoSuchFile) }, open: { f.store })
        let model = GymSettingsModel(operations: GymOperations(catalogOperations: catalog, open: { f.store }))
        try model.apply(.create(name: "Local"))
        try model.load()
        #expect(model.catalogFailed)
        let id = try #require(model.catalog?.activeGymID)
        try model.apply(.rename(id, name: "Renamed"))
        #expect(try f.store.gymCatalog().gyms.first?.name == "Renamed")
    }

    @Test func linkingKeepsTheRoutineAndSwitchingArchivesItInTheOriginalGym() throws {
        let f = try GymFixture()
        let model = f.model
        try model.apply(.create(name: "Local"))
        let id = try #require(model.catalog?.activeGymID)
        let routine = try f.saveRoutine(in: id)
        try model.confirm(model.preview(gymID: id, profileID: f.profile.id), choices: [:])
        #expect(model.catalog?.activeGymID == id)
        #expect(try f.store.activeRoutine()?.id == routine.id)
        try model.apply(.create(name: "Other"))
        let other = try #require(model.catalog?.gyms.first { $0.id != id })
        try model.apply(.select(other.id))
        #expect(try f.store.gymCatalog().activeGymID == other.id)
        #expect(try f.store.activeRoutine() == nil)
        #expect(try f.store.archivedRoutines(in: id).map(\.id) == [routine.id])
        #expect(try f.store.archivedRoutines(in: other.id).isEmpty)
    }

    @Test func localWeightsAndHistoricalStationSurviveRefreshAndRelink() throws {
        let f = try GymFixture()
        let model = f.model
        try model.create(profileID: f.profile.id)
        let gym = try #require(model.catalog?.gyms.first)
        var item = try #require(gym.equipment.first)
        item.availableLoads = [7]
        try model.apply(.saveEquipment(item, in: gym.id, updatingExisting: true))
        try model.apply(.saveInventory([], for: .dumbbells, in: gym.id))
        let routine = try f.saveRoutine(in: gym.id, equipmentID: item.id)
        let session = try f.start(routine)
        let performance = SetPerformance(
            segments: [.repetitions(8)],
            load: ExerciseLoad(amount: 7, unit: .kg, representation: .combined, implementCount: 1))
        let action = SessionCommand.Action.completeSet(
            exerciseID: routine.plan.days[0].exercises[0].id,
            number: 1, performance: performance)
        _ = try f.store.apply(.init(sessionID: session, action: action), clock: GymClock())
        _ = try f.store.apply(.init(sessionID: session, action: .finish), clock: GymClock())
        f.profile.version += 1
        f.profile.machines[0].availableLoads = [10, 20]
        f.profile.inventories[.dumbbells] = [InventoryWeight(20, .kg)]
        let reopened = f.model
        try reopened.load()
        #expect(reopened.catalog?.gyms.first?.catalogLink?.base.version == 2)
        #expect(reopened.catalog?.gyms.first?.inventory.dumbbells.isEmpty == true)
        try reopened.unlink(gymID: gym.id)
        #expect(reopened.catalog?.gyms.first?.catalogLink?.linked == false)
        try reopened.confirm(reopened.preview(gymID: gym.id, profileID: f.profile.id), choices: [:])
        let saved = try #require(try f.store.gymCatalog().gyms.first)
        #expect(saved.equipment == [item])
        #expect(saved.inventory.dumbbells.isEmpty)
        #expect(saved.catalogLink?.mapping["curl"] == item.id)
        #expect(try f.store.activeRoutine()?.id == routine.id)
        let history = try #require(try f.store.loadHistory(in: gym.id)["Curl"])
        #expect(history.exercise.equipmentID == item.id)
        #expect(history.station == "15" && history.load.amount == 7)
    }

    @Test func cancelledAndStaleDeletionLeaveSelectionAndRoutineIntact() throws {
        let f = try GymFixture()
        let model = f.model
        try model.apply(.create(name: "Local"))
        let id = try #require(model.catalog?.activeGymID)
        let routine = try f.saveRoutine(in: id)
        try model.apply(.create(name: "Other"))
        _ = try model.previewDeletion(id)
        #expect(try f.store.gymCatalog().gyms.count == 2)
        #expect(try f.store.activeRoutine()?.id == routine.id)
        let review = try model.previewDeletion(id)
        let replacement = try #require(review.replacements.first)
        _ = try f.store.deleteGym(replacement.id)
        _ = try f.store.createGym(name: replacement.name)
        #expect(throws: GymProfileError.invalidReplacement) {
            try model.confirmDeletion(review, replacingWith: replacement.id)
        }
        let fresh = try model.previewDeletion(id)
        let newID = try #require(fresh.replacements.first?.id)
        let session = try f.start(routine)
        #expect(throws: RoutineEditorError.openSession(session)) { try model.previewDeletion(id) }
        #expect(throws: RoutineEditorError.openSession(session)) {
            try model.confirmDeletion(fresh, replacingWith: newID)
        }
        let catalog = try f.store.gymCatalog()
        #expect(catalog.activeGymID == id && Set(catalog.gyms.map(\.id)) == [id, newID])
        #expect(try f.store.activeRoutine()?.id == routine.id)
        #expect(try f.store.archivedRoutines(in: id).isEmpty)
        _ = try f.store.apply(.init(sessionID: session, action: .finish), clock: GymClock())
        try model.confirmDeletion(model.previewDeletion(id), replacingWith: newID)
        #expect(model.catalog?.activeGymID == newID)
        #expect(try f.store.archivedRoutines(in: id).map(\.id) == [routine.id])
    }
}
