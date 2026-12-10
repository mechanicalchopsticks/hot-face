import Foundation

public struct HistoryCSVFile: Equatable, Sendable {
    public let name: String
    public let data: Data

    package init(name: String, data: Data) {
        self.name = name
        self.data = data
    }
}
