import Foundation
import TrainingDomain

public struct GymCatalogProfile: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public var name: String
    public var version: Int
    public var inventories: GymInventory
    public var machines: [Machine]
    public var exercises: [Exercise]
    public var photoImport: SheetRules

    public struct Machine: Codable, Equatable, Identifiable, Sendable {
        public let id: String
        public var name: String
        public var station: String
        public var kind: EquipmentDescription.Kind
        public var unit: ExerciseLoad.Unit
        public var availableLoads: [Decimal]?
        public var baseWeight: Decimal?
        public var maximumAddedWeightPerSide: Decimal?
        public var inventory: String?

        func equipment(id: UUID) -> EquipmentDescription {
            var item = EquipmentDescription(id: id, name: name, kind: kind, unit: unit)
            item.station = station
            item.availableLoads = availableLoads ?? []
            item.baseWeight = baseWeight
            item.maximumAddedWeightPerSide = maximumAddedWeightPerSide
            return item
        }
    }

    public struct Exercise: Codable, Equatable, Identifiable, Sendable {
        public let id: String
        public let name: String
        public let aliases: [String]?
        public let variants: [String]?
        public let machines: [String]?
        public let equipmentTypes: [EquipmentDescription.Kind]?
    }

    public struct SheetRules: Codable, Equatable, Sendable {
        public let enabled: Bool
        public let stationColumn: String?
        public let dayLegend: String?
        public let sets: String?
        public let rests: String?
        public let loads: String?
        public let unassignedAbdominals: String?
    }

    public func candidates(named name: String) -> [Exercise] {
        exercises.filter { exercise in
            ([exercise.name] + (exercise.aliases ?? [])).contains {
                $0.compare(name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
            }
        }
    }

    public static func decodeProfiles(from data: Data) throws -> [Self] {
        struct Catalog: Decodable { let profiles: [GymCatalogProfile] }
        return try JSONDecoder().decode(Catalog.self, from: data).profiles
    }
}

public struct GymCatalogLink: Codable, Equatable, Sendable {
    public internal(set) var base: GymCatalogProfile
    public internal(set) var linked: Bool
    public internal(set) var mapping: [String: UUID]
    public internal(set) var retired: Set<UUID>

    public var importRules: GymCatalogProfile.SheetRules? {
        linked && base.photoImport.enabled ? base.photoImport : nil
    }
}

public struct CatalogGym: Equatable, Identifiable, Sendable {
    public let id: UUID
    public internal(set) var name: String
    public internal(set) var inventory: GymInventory
    public internal(set) var equipment: [EquipmentDescription]
    public internal(set) var link: GymCatalogLink?

    package init(
        id: UUID, name: String, inventory: GymInventory, equipment: [EquipmentDescription], link: GymCatalogLink?
    ) {
        self.id = id
        self.name = name
        self.inventory = inventory
        self.equipment = equipment
        self.link = link
    }
}

public protocol GymCatalogStorage {
    func catalogGyms() throws -> [CatalogGym]
    func commitCatalogGym(_ gym: CatalogGym, replacing original: CatalogGym?) throws
}

public enum GymCatalogError: Error, Equatable {
    case stalePreview, missingProfile, invalidChoice, reviewRequired
}
