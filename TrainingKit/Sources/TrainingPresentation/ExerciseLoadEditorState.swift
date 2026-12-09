import TrainingDomain

public struct ExerciseLoadEditorState {
    private let equipment: EquipmentDescription
    public private(set) var count: Int
    public private(set) var representation: ExerciseLoad.Representation

    public init(load: PrescribedLoad, equipment: EquipmentDescription) {
        self.equipment = equipment
        let value = load.value
        count = value?.implementCount ?? 1
        let initial: ExerciseLoad.Representation
        switch equipment.kind {
        case .barbell, .plateLoadedMachine: initial = .perSide
        case .dumbbell: initial = .perImplement
        default: initial = .combined
        }
        representation = value?.representation ?? initial
    }

    public var representations: [ExerciseLoad.Representation] {
        switch equipment.kind {
        case .dumbbell: [.perImplement, .combined]
        case .barbell, .plateLoadedMachine:
            equipment.baseWeight == nil ? [.perSide, .totalAdded] : [.perSide, .totalAdded, .includingEquipment]
        default: [.combined]
        }
    }

    public func displayed(_ value: ExerciseLoad, as target: ExerciseLoad.Representation) -> ExerciseLoad? {
        let base = equipment.baseWeight.map { equipment.unit.converted($0, to: value.unit) }
        return try? value.displayed(as: target, equipmentWeightInLoadUnit: base)
    }

    public mutating func changeRepresentation(_ target: ExerciseLoad.Representation, load: inout PrescribedLoad) {
        if let current = load.value {
            guard let converted = displayed(current, as: target) else { return }
            replaceValue(converted, load: &load)
        }
        representation = target
    }

    public mutating func changeCount(_ newCount: Int, load: inout PrescribedLoad) {
        if let current = load.value {
            guard var individual = displayed(current, as: .perImplement) else { return }
            individual.implementCount = newCount
            guard let converted = displayed(individual, as: representation) else { return }
            replaceValue(converted, load: &load)
        }
        count = newCount
    }

    private func replaceValue(_ value: ExerciseLoad, load: inout PrescribedLoad) {
        if case .estimated = load { load = .estimated(value) } else { load = .confirmed(value) }
    }
}
