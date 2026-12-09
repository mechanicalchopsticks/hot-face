import Foundation
import TrainingDomain

public enum GymProfileError: Error, Equatable {
    case missingGym, missingInventory, emptyName, invalidLoads, invalidReplacement, missingEquipment
}

public protocol GymManaging {
    func gymCatalog() throws -> GymCatalog
    func createGym(name: String) throws -> GymCatalog
    func renameGym(_ gymID: UUID, name: String) throws -> GymCatalog
    func selectGym(_ gymID: UUID) throws -> GymCatalog
    func saveInventory(_ weights: [InventoryWeight], for kind: GymInventory.Kind, in gymID: UUID) throws -> GymCatalog
    func saveEquipment(_ equipment: EquipmentDescription, in gymID: UUID, updatingExisting: Bool) throws -> GymCatalog
    func deleteEquipment(_ equipmentID: UUID, in gymID: UUID) throws -> GymCatalog
    func checkGymDeletion(_ gymID: UUID) throws -> GymCatalog
    func deleteGym(_ gymID: UUID, replacingWith replacement: UUID?) throws -> GymCatalog
}

public struct GymDeletionPreview {
    public let gym: GymProfile
    public let replacements: [GymProfile]
}

public struct GymOperations {
    public enum Edit {
        case create(name: String)
        case rename(UUID, name: String)
        case select(UUID)
        case saveInventory([InventoryWeight], for: GymInventory.Kind, in: UUID)
        case saveEquipment(EquipmentDescription, in: UUID, updatingExisting: Bool)
        case deleteEquipment(UUID, in: UUID)
    }

    public let catalogOperations: GymCatalogOperations
    private let open: () throws -> any GymManaging

    public init(catalogOperations: GymCatalogOperations, open: @escaping () throws -> any GymManaging) {
        self.catalogOperations = catalogOperations
        self.open = open
    }

    public func catalog() throws -> GymCatalog { try open().gymCatalog() }

    public func apply(_ edit: Edit) throws -> GymCatalog {
        let store = try open()
        switch edit {
        case .create(let name): return try store.createGym(name: name)
        case .rename(let id, let name): return try store.renameGym(id, name: name)
        case .select(let id): return try store.selectGym(id)
        case .saveInventory(let weights, let kind, let id): return try store.saveInventory(weights, for: kind, in: id)
        case .saveEquipment(let item, let id, let existing):
            return try store.saveEquipment(item, in: id, updatingExisting: existing)
        case .deleteEquipment(let item, let id): return try store.deleteEquipment(item, in: id)
        }
    }

    public func previewDeletion(_ id: UUID) throws -> GymDeletionPreview {
        let catalog = try open().checkGymDeletion(id)
        guard let gym = catalog.gyms.first(where: { $0.id == id }) else { throw GymProfileError.missingGym }
        let replacements = catalog.activeGymID == id ? catalog.gyms.filter { $0.id != id } : []
        return GymDeletionPreview(gym: gym, replacements: replacements)
    }

    public func confirmDeletion(_ preview: GymDeletionPreview, replacingWith replacement: UUID?) throws -> GymCatalog {
        guard replacement.map({ id in preview.replacements.contains { $0.id == id } }) ?? preview.replacements.isEmpty
        else { throw GymProfileError.invalidReplacement }
        // The store rechecks open sessions and replacement eligibility in the write transaction.
        return try open().deleteGym(preview.gym.id, replacingWith: replacement)
    }
}
