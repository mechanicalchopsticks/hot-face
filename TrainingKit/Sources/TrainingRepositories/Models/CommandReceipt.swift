import Foundation
import SwiftData
import TrainingDomain

extension TrainingSchemaV1 {
    @Model
    final class CommandReceipt {
        @Attribute(.unique) private(set) var id: UUID
        private var commandData: Data

        init(_ command: SessionCommand) throws {
            id = command.id
            commandData = try JSONEncoder().encode(command)
        }

        var command: SessionCommand {
            get throws { try JSONDecoder().decode(SessionCommand.self, from: commandData) }
        }
    }
}
