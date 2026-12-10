import Foundation

public struct HistorySnapshot: Sendable {
    public let history: WorkoutHistory
    public let changes: [PrescriptionHistoryEntry]

    public init(history: WorkoutHistory, changes: [PrescriptionHistoryEntry]) {
        self.history = history
        self.changes = changes
    }
}

public protocol HistoryReading {
    func historySnapshot() throws -> HistorySnapshot
    func exportHistoryCSV() throws -> [HistoryCSVFile]
}

public struct HistoryOperations {
    private let open: () throws -> any HistoryReading

    public init(open: @escaping () throws -> any HistoryReading) {
        self.open = open
    }

    public func load() throws -> HistorySnapshot { try open().historySnapshot() }
    public func exportCSV() throws -> [HistoryCSVFile] { try open().exportHistoryCSV() }
}
