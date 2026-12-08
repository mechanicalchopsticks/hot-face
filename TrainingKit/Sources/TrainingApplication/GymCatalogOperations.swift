import Foundation
import TrainingDomain

public struct GymLinkPreview: Identifiable {
    public enum Choice: Hashable {
        case keepLocal(UUID)
        case useProfile(UUID)
        case omit
    }
    public let original: CatalogGym
    public let profile: GymCatalogProfile
    public let candidates: [String: [EquipmentDescription]]
    public var id: UUID { original.id }

    public func mappedID(for machineID: String) -> UUID? {
        guard let link = original.link, link.base.id == profile.id else { return nil }
        return link.mapping[machineID]
    }

    public var inventoryDifferences: [GymInventory.Kind] {
        GymInventory.Kind.allCases.filter { original.inventory[$0] != profile.inventories[$0] }
    }
}

public struct GymCatalogOperations {
    private let lookup: () throws -> [GymCatalogProfile]
    private let open: () throws -> any GymCatalogStorage

    public init(lookup: @escaping () throws -> [GymCatalogProfile], open: @escaping () throws -> any GymCatalogStorage)
    {
        self.lookup = lookup
        self.open = open
    }

    public func profiles() throws -> [GymCatalogProfile] { try lookup() }

    private func profile(_ id: String) throws -> GymCatalogProfile {
        guard let value = try lookup().first(where: { $0.id == id }) else { throw GymCatalogError.missingProfile }
        return value
    }

    @discardableResult
    public func create(profileID: String) throws -> UUID {
        let base = try profile(profileID)
        let gym = CatalogGym(id: UUID(), name: base.name, inventory: base.inventories, equipment: [], link: nil)
        let result = try reconcile(preview(gym, base), choices: [:], replaceInventories: [])
        try open().commitCatalogGym(result, replacing: nil)
        return gym.id
    }

    public func preview(gymID: UUID, profileID: String) throws -> GymLinkPreview {
        guard let gym = try open().catalogGyms().first(where: { $0.id == gymID }) else {
            throw GymCatalogError.stalePreview
        }
        let incoming = try profile(profileID)
        if let link = gym.link, link.base.id == incoming.id, link.base.version > incoming.version {
            throw GymCatalogError.stalePreview
        }
        return preview(gym, incoming)
    }

    private func preview(_ gym: CatalogGym, _ profile: GymCatalogProfile) -> GymLinkPreview {
        var candidates: [String: [EquipmentDescription]] = [:]
        let previous = gym.link.flatMap { $0.base.id == profile.id ? $0 : nil }
        for machine in profile.machines {
            let known = previous?.mapping[machine.id]
            // A reviewed identity stays authoritative even if another local item shares its station.
            if let known {
                guard gym.equipment.contains(where: { $0.id == known }),
                    previous?.base.machines.first(where: { $0.id == machine.id })?.station != machine.station
                else { continue }
            }
            let matches = gym.equipment.filter {
                $0.station?.caseInsensitiveCompare(machine.station) == .orderedSame && $0.id != known
            }
            if !matches.isEmpty {
                candidates[machine.id] = matches
            }
        }
        return GymLinkPreview(original: gym, profile: profile, candidates: candidates)
    }

    public func confirm(
        _ review: GymLinkPreview, choices: [String: GymLinkPreview.Choice],
        replaceInventories: Set<GymInventory.Kind> = []
    ) throws {
        guard try profile(review.profile.id) == review.profile else { throw GymCatalogError.stalePreview }
        let gym = try reconcile(review, choices: choices, replaceInventories: replaceInventories)
        try open().commitCatalogGym(gym, replacing: review.original)
    }

    public func unlink(gymID: UUID) throws {
        let store = try open()
        guard let gym = try store.catalogGyms().first(where: { $0.id == gymID }), gym.link?.linked == true else {
            throw GymCatalogError.stalePreview
        }
        var local = gym
        local.link?.linked = false
        try store.commitCatalogGym(local, replacing: gym)
    }

    /// Leave identity conflicts pending for Settings. Each gym is committed independently.
    public func updateLinkedGyms() throws {
        let profiles = try lookup()
        let store = try open()
        for gym in try store.catalogGyms() {
            guard let link = gym.link, link.linked,
                let incoming = profiles.first(where: { $0.id == link.base.id && $0.version > link.base.version })
            else { continue }
            let review = preview(gym, incoming)
            guard review.candidates.isEmpty else { continue }
            let updated = try reconcile(review, choices: [:], replaceInventories: [])
            try store.commitCatalogGym(updated, replacing: gym)
        }
    }

    private func reconcile(
        _ review: GymLinkPreview, choices: [String: GymLinkPreview.Choice],
        replaceInventories: Set<GymInventory.Kind>
    ) throws -> CatalogGym {
        var gym = review.original
        let incoming = review.profile
        let prior = gym.link.flatMap { $0.base.id == incoming.id ? $0 : nil }
        var mapping = prior?.mapping ?? [:]
        var retired = gym.link?.retired ?? []
        if gym.name == prior?.base.name { gym.name = incoming.name }
        for kind in GymInventory.Kind.allCases {
            if replaceInventories.contains(kind) || gym.inventory[kind] == prior?.base.inventories[kind] {
                gym.inventory[kind] = incoming.inventories[kind]
            }
        }
        let activeIDs = Set(incoming.machines.map(\.id))
        for (id, local) in mapping where !activeIDs.contains(id) { retired.insert(local) }
        for machine in incoming.machines {
            if let matches = review.candidates[machine.id] {
                guard let choice = choices[machine.id] else { throw GymCatalogError.reviewRequired }
                switch choice {
                case .omit:
                    // An absent mapped UUID is a removal marker, including across future releases.
                    if mapping[machine.id] == nil { mapping[machine.id] = UUID() }
                    continue
                case .keepLocal(let id), .useProfile(let id):
                    guard matches.contains(where: { $0.id == id }), !mapping.values.contains(id),
                        let index = gym.equipment.firstIndex(where: { $0.id == id })
                    else { throw GymCatalogError.invalidChoice }
                    if choice == .useProfile(id) { gym.equipment[index] = machine.equipment(id: id) }
                    mapping[machine.id] = id
                    retired.remove(id)
                }
            } else if let id = mapping[machine.id] {
                retired.remove(id)
                guard let index = gym.equipment.firstIndex(where: { $0.id == id }),
                    let old = prior?.base.machines.first(where: { $0.id == machine.id })
                else { continue }
                gym.equipment[index].applyChanges(from: old.equipment(id: id), to: machine.equipment(id: id))
            } else {
                let item = machine.equipment(id: UUID())
                gym.equipment.append(item)
                mapping[machine.id] = item.id
            }
        }
        gym.link = GymCatalogLink(base: incoming, linked: true, mapping: mapping, retired: retired)
        return gym
    }
}

extension EquipmentDescription {
    fileprivate mutating func applyChanges(from old: Self, to new: Self) {
        if name == old.name { name = new.name }
        if station == old.station { station = new.station }
        // A changed unit or kind must never reinterpret locally edited weights.
        if kind != new.kind || unit != new.unit {
            guard kind == old.kind, unit == old.unit, availableLoads == old.availableLoads,
                baseWeight == old.baseWeight, maximumAddedWeightPerSide == old.maximumAddedWeightPerSide
            else { return }
            kind = new.kind
            unit = new.unit
        }
        guard kind == new.kind, unit == new.unit else { return }
        if availableLoads == old.availableLoads { availableLoads = new.availableLoads }
        if baseWeight == old.baseWeight { baseWeight = new.baseWeight }
        if maximumAddedWeightPerSide == old.maximumAddedWeightPerSide {
            maximumAddedWeightPerSide = new.maximumAddedWeightPerSide
        }
    }
}
