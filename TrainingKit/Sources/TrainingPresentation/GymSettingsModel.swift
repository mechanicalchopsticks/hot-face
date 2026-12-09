import Foundation
import Observation
import TrainingApplication
import TrainingDomain

@Observable
@MainActor
public final class GymSettingsModel {
    public private(set) var catalog: GymCatalog?
    public private(set) var profiles: [GymCatalogProfile] = []
    public private(set) var catalogFailed = false
    private let operations: GymOperations

    public init(operations: GymOperations) { self.operations = operations }

    public func load() throws {
        do {
            profiles = try operations.catalogOperations.profiles()
            try operations.catalogOperations.updateLinkedGyms()
            catalogFailed = false
        } catch { catalogFailed = true }
        try refresh()
    }

    public func refresh() throws { catalog = try operations.catalog() }

    public func apply(_ edit: GymOperations.Edit) throws { catalog = try operations.apply(edit) }

    public func create(profileID: String) throws {
        try operations.catalogOperations.create(profileID: profileID)
        try refresh()
    }

    public func preview(gymID: UUID, profileID: String) throws -> GymLinkPreview {
        try operations.catalogOperations.preview(gymID: gymID, profileID: profileID)
    }

    public func confirm(
        _ review: GymLinkPreview, choices: [String: GymLinkPreview.Choice],
        replaceInventories: Set<GymInventory.Kind> = []
    ) throws {
        try operations.catalogOperations.confirm(review, choices: choices, replaceInventories: replaceInventories)
        try refresh()
    }

    public func unlink(gymID: UUID) throws {
        try operations.catalogOperations.unlink(gymID: gymID)
        try refresh()
    }

    public func previewDeletion(_ id: UUID) throws -> GymDeletionPreview {
        try operations.previewDeletion(id)
    }

    public func confirmDeletion(_ preview: GymDeletionPreview, replacingWith replacement: UUID?) throws {
        catalog = try operations.confirmDeletion(preview, replacingWith: replacement)
    }
}
