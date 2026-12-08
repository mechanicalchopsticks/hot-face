import Foundation
import SwiftData
import Testing
import TrainingApplication
import TrainingDomain
import TrainingRepositories

private struct Clock: WorkoutClock { let now = Date(timeIntervalSinceReferenceDate: 10) }

private final class CatalogFixture {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    var profile: GymCatalogProfile
    var store: CoordinatedModelStore { CoordinatedModelStore(trainingDirectory: directory) }
    var operations: GymCatalogOperations { GymCatalogOperations(lookup: { [self.profile] }, open: { self.store }) }

    init() throws {
        let data = Data(
            """
            {"profiles":[{"id":"gym","name":"Power House Zaragoza","version":1,
            "inventories":{"plates":[],"fixedBars":[],"dumbbells":[{"unit":"kg","amount":5}]},
            "machines":[{"id":"curl","station":"15","name":"Curl","kind":"selectorizedMachine","unit":"kg","availableLoads":[5,10]},
            {"id":"press","station":"07","name":"Press","kind":"plateLoadedMachine","unit":"lb","inventory":"plates"}],
            "exercises":[{"id":"a","name":"Curl A","aliases":["Curl"],"machines":["curl"]},
            {"id":"b","name":"Curl B","aliases":["Curl"],"machines":["curl"]}],
            "photoImport":{"enabled":true,"stationColumn":"MAQ","dayLegend":"perSheet","rests":"settings",
                "sets":"settingsWithPrintedOverride","loads":"performedHistory"}}]}
            """.utf8)
        profile = try #require(try GymCatalogProfile.decodeProfiles(from: data).first)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: directory) }

    func gym() throws -> GymProfile { try #require(try store.gymCatalog().gyms.first) }
}

struct GymCatalogTests {
    @Test func oldCustomGymRequiresExplicitLink() throws {
        let f = try CatalogFixture()
        let source = try #require(
            Bundle.module.url(forResource: "before-gym-catalog", withExtension: "store", subdirectory: "Fixtures"))
        try FileManager.default.copyItem(at: source, to: f.directory.appendingPathComponent("training.store"))
        try f.operations.updateLinkedGyms()
        let gym = try f.gym()
        #expect(gym.name == f.profile.name && gym.catalogLink == nil)
        #expect(gym.inventory.fixedBars.isEmpty)
        let preview = try f.operations.preview(gymID: gym.id, profileID: f.profile.id)
        #expect(try f.gym().catalogLink == nil)
        _ = try f.store.renameGym(gym.id, name: "Edit")
        #expect(throws: GymCatalogError.stalePreview) { try f.operations.confirm(preview, choices: [:]) }
        #expect(try f.gym().equipment.isEmpty)
        let fresh = try f.operations.preview(gymID: gym.id, profileID: f.profile.id)
        try f.operations.confirm(fresh, choices: [:])
        #expect(try f.gym().catalogLink?.importRules?.stationColumn == "MAQ")
        #expect(try f.gym().name == "Edit")
        #expect(try f.store.gymCatalog().activeGymID == gym.id)
    }

    @Test func offlineCreationAndLocalOverridesSurviveUpdates() throws {
        let f = try CatalogFixture()
        let id = try f.operations.create(profileID: f.profile.id)
        let original = try f.gym()
        #expect(original.catalogLink?.base.candidates(named: "curl").count == 2)
        var item = original.equipment[0]
        item.availableLoads = [7]
        _ = try f.store.saveEquipment(item, in: id, updatingExisting: true)
        _ = try f.store.saveInventory([], for: .dumbbells, in: id)
        f.profile.version = 2
        f.profile.machines[0].name = "Seated curl"
        f.profile.machines[0].availableLoads = [5, 10, 15]
        f.profile.machines.removeLast()
        f.profile.inventories[.dumbbells] = [InventoryWeight(15, .kg)]
        try f.operations.updateLinkedGyms()
        try f.operations.updateLinkedGyms()
        let updated = try f.gym()
        #expect(updated.inventory.dumbbells.isEmpty)
        #expect(updated.assignableEquipment().map(\.id) == [item.id])
        var exercise = ExercisePrescription(name: "Press", sets: 1, segments: [.repetitions(8)])
        updated.assignEquipment(original.equipment[1].id, to: &exercise)
        #expect(exercise.equipmentID == nil)
        #expect(updated.equipment(withID: original.equipment[1].id)?.name == "Press")
        #expect(updated.equipment[0].availableLoads == [7])
        #expect(updated.equipment[0].name == "Seated curl")
        #expect(updated.catalogLink?.base.machines[0].availableLoads == [5, 10, 15])
        _ = try f.store.deleteEquipment(item.id, in: id)
        f.profile.version = 3
        try f.operations.updateLinkedGyms()
        #expect(try f.gym().assignableEquipment().isEmpty)
    }

    @Test func linkingAndRelinkingPreserveIdentityAndHistory() throws {
        let f = try CatalogFixture()
        let id = try #require(try f.store.createGym(name: "Local").activeGymID)
        var local = EquipmentDescription(name: "Local curl", kind: .selectorizedMachine, unit: .kg)
        local.station = "15"
        _ = try f.store.saveEquipment(local, in: id)
        var exercise = ExercisePrescription(name: "Curl", sets: 1, segments: [.repetitions(8)])
        exercise.equipmentID = local.id
        let day = RoutineDay(name: "Day", exercises: [exercise])
        var routine = ManualRoutine(gymID: id)
        routine.plan = RoutinePlan(name: "Plan", days: [day])
        let archived = routine.copy()
        try f.store.saveRoutine(archived)
        try f.store.saveRoutine(routine)
        // Attachments are outside SwiftData. Use opaque bytes until routine-photo-import defines its format.
        let attachment = f.directory.appendingPathComponent(routine.id.uuidString + ".jpg")
        let bytes = Data([0xff, 0xd8, 0xff, 0xd9])
        try bytes.write(to: attachment)
        let sessionID = UUID()
        func apply(_ action: SessionCommand.Action) throws {
            _ = try f.store.apply(.init(sessionID: sessionID, action: action), clock: Clock())
        }
        try apply(.start(routineID: routine.id, gymID: id, dayID: day.id, cycleID: nil))
        try apply(.logCurrentSet(exerciseID: exercise.id, number: 1))
        try apply(.rateFinished(exerciseID: exercise.id, effort: .easy))
        let preview = try f.operations.preview(gymID: id, profileID: f.profile.id)
        #expect(throws: GymCatalogError.reviewRequired) { try f.operations.confirm(preview, choices: [:]) }
        try f.operations.confirm(preview, choices: ["curl": .keepLocal(local.id)])
        try f.operations.unlink(gymID: id)
        let independent = try f.gym()
        #expect(independent.catalogLink?.importRules == nil)
        #expect(independent.equipment.count == 2)
        f.profile.version = 2
        try f.operations.updateLinkedGyms()
        #expect(try f.gym().catalogLink?.base.version == 1)
        let again = try f.operations.preview(gymID: id, profileID: f.profile.id)
        try f.operations.confirm(again, choices: [:])
        #expect(try f.gym().equipment == independent.equipment)
        #expect(try f.gym().catalogLink?.mapping["curl"] == local.id)
        #expect(try f.store.activeRoutine()?.id == routine.id)
        #expect(try f.store.archivedRoutines(in: id).first?.id == archived.id)
        #expect(try f.store.activeRoutine()?.plan.days.first?.exercises.first?.equipmentID == local.id)
        #expect(try f.store.workoutSummary(id: sessionID).exercises.first?.sets.count == 1)
        let balance = try f.store.withContext {
            try $0.fetch(FetchDescriptor<TrainingSchemaV1.Progression>()).first { $0.exerciseID == exercise.id }?
                .balance
        }
        #expect(balance == 1)
        #expect(try Data(contentsOf: attachment) == bytes)
    }
}

private struct ConcurrentEdit: GymCatalogStorage {
    let store: CoordinatedModelStore
    func catalogGyms() throws -> [CatalogGym] { try store.catalogGyms() }
    func commitCatalogGym(_ gym: CatalogGym, replacing original: CatalogGym?) throws {
        _ = try store.renameGym(gym.id, name: "Edited during update")
        try store.commitCatalogGym(gym, replacing: original)
    }
}

extension GymCatalogTests {
    @Test func competingWriteRejectsEntireUpgradeAndRetryAddsStationOnce() throws {
        let f = try CatalogFixture()
        let addition = f.profile.machines.removeLast()
        let id = try f.operations.create(profileID: f.profile.id)
        let before = try f.gym()
        f.profile.machines.append(addition)
        f.profile.inventories[.plates] = [InventoryWeight(15, .kg)]
        f.profile.version += 1
        let racing = GymCatalogOperations(lookup: { [f.profile] }, open: { ConcurrentEdit(store: f.store) })
        #expect(throws: GymCatalogError.stalePreview) { try racing.updateLinkedGyms() }
        let unchanged = try f.gym()
        #expect(unchanged.catalogLink == before.catalogLink)
        #expect(unchanged.equipment == before.equipment)
        #expect(unchanged.inventory == before.inventory)
        try f.operations.updateLinkedGyms()
        try f.operations.updateLinkedGyms()
        let updated = try f.gym()
        #expect(updated.id == id && updated.name == "Edited during update")
        #expect(updated.equipment.count == 2 && updated.inventory == f.profile.inventories)
        #expect(updated.catalogLink?.base.version == 2)
    }

    @Test func ambiguousStationRequiresExplicitChoiceAndPreservesOtherEquipment() throws {
        let f = try CatalogFixture()
        let id = try #require(try f.store.createGym(name: "Local").activeGymID)
        var first = EquipmentDescription(name: "First", kind: .selectorizedMachine, unit: .lb)
        var second = EquipmentDescription(name: "Second", kind: .selectorizedMachine, unit: .kg)
        first.station = "15"
        second.station = "15"
        _ = try f.store.saveEquipment(first, in: id)
        _ = try f.store.saveEquipment(second, in: id)
        let preview = try f.operations.preview(gymID: id, profileID: f.profile.id)
        #expect(preview.candidates["curl"]?.count == 2)
        #expect(throws: GymCatalogError.invalidChoice) {
            try f.operations.confirm(preview, choices: ["curl": .keepLocal(UUID())])
        }
        try f.operations.confirm(preview, choices: ["curl": .useProfile(first.id)], replaceInventories: [.plates])
        let gym = try f.gym()
        #expect(gym.inventory.plates.isEmpty)
        #expect(gym.equipment(withID: first.id)?.name == "Curl")
        #expect(gym.equipment(withID: second.id) == second)
        #expect(gym.equipment.count == 3)
        f.profile.version += 1
        f.profile.machines[0].name = "Updated"
        try f.operations.updateLinkedGyms()
        #expect(try f.gym().equipment(withID: first.id)?.name == "Updated")
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["HOTFACE_GYM_CATALOG"] != nil))
    func packagedProfileCreatesConfirmedStationsOffline() throws {
        let f = try CatalogFixture()
        let file = try #require(ProcessInfo.processInfo.environment["HOTFACE_GYM_CATALOG"])
        let profiles = try GymCatalogProfile.decodeProfiles(from: Data(contentsOf: URL(fileURLWithPath: file)))
        let operations = GymCatalogOperations(lookup: { profiles }, open: { f.store })
        try operations.create(profileID: "power-house-zaragoza")
        let gym = try f.gym()
        #expect(gym.name == "Power House Zaragoza")
        #expect(gym.catalogLink?.importRules?.stationColumn == "MAQ")
        for station in ["14", "15", "16"] {
            let machine = try #require(gym.equipment.first { $0.station == station })
            #expect(machine.kind == .selectorizedMachine && machine.unit == .kg)
            #expect(gym.loadOptions(for: machine.id).map(\.amount) == (1...26).map { Decimal($0 * 5) })
        }
    }
}
