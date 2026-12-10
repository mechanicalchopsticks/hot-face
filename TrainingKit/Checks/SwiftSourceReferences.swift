import Foundation
import SwiftParser
import SwiftSyntax

private struct Reference: Encodable {
    let name: String
    let line: Int
}

private struct SourceReferences: Encodable {
    var imports: [Reference] = []
    var storeAccesses: [Reference] = []
}

private final class Visitor: SyntaxVisitor {
    private static let storeNames: Set<String> = [
        "openStore", "TrainingStoreFactory", "TrainingStorage", "CoordinatedModelStore", "withContext",
    ]
    private let locations: SourceLocationConverter
    var references = SourceReferences()

    init(path: String, tree: SourceFileSyntax) {
        locations = SourceLocationConverter(fileName: path, tree: tree)
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: ImportDeclSyntax) -> SyntaxVisitorContinueKind {
        if let component = node.path.first {
            references.imports.append(reference(to: component.name, at: node.importKeyword))
        }
        return .skipChildren
    }

    override func visit(_ token: TokenSyntax) -> SyntaxVisitorContinueKind {
        if case .identifier = token.tokenKind {
            let identifier = referenceName(token)
            if Self.storeNames.contains(identifier) {
                references.storeAccesses.append(reference(to: token, at: token))
            }
        }
        return .visitChildren
    }

    private func referenceName(_ token: TokenSyntax) -> String {
        token.text.trimmingCharacters(in: CharacterSet(charactersIn: "`"))
    }

    private func reference(to token: TokenSyntax, at start: TokenSyntax) -> Reference {
        Reference(
            name: referenceName(token), line: locations.location(for: start.positionAfterSkippingLeadingTrivia).line)
    }
}

private var files: [String: SourceReferences] = [:]
for path in CommandLine.arguments.dropFirst() {
    let source = try String(contentsOfFile: path, encoding: .utf8)
    let tree = Parser.parse(source: source)
    let visitor = Visitor(path: path, tree: tree)
    visitor.walk(tree)
    files[path] = visitor.references
}
FileHandle.standardOutput.write(try JSONEncoder().encode(files))
