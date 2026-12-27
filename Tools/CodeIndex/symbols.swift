import Foundation
import SwiftParser
import SwiftSyntax

struct Entry: Encodable {
    let file, name, kind: String
    let line, end: Int
}

var entries: [Entry] = []
for file in CommandLine.arguments.dropFirst() {
    let source = try String(contentsOfFile: file, encoding: .utf8)
    let tree = Parser.parse(source: source)
    let loc = SourceLocationConverter(fileName: file, tree: tree)
    func scan(_ n: Syntax, _ owner: String) {
        func record(_ name: String, _ kind: String) -> String {
            let full = owner.isEmpty ? name : owner + "." + name
            entries.append(Entry(file: file, name: full, kind: kind,
                line: loc.location(for: n.positionAfterSkippingLeadingTrivia).line,
                end: loc.location(for: n.endPositionBeforeTrailingTrivia).line))
            return full
        }
        func signature(_ p: FunctionParameterClauseSyntax) -> String {
            "(" + p.parameters.map { $0.firstName.text + ":" }.joined() + ")"
        }
        var scope = owner
        if let d = n.as(ClassDeclSyntax.self) { scope = record(d.name.text, "class") }
        else if let d = n.as(StructDeclSyntax.self) { scope = record(d.name.text, "struct") }
        else if let d = n.as(EnumDeclSyntax.self) { scope = record(d.name.text, "enum") }
        else if let d = n.as(ProtocolDeclSyntax.self) { scope = record(d.name.text, "protocol") }
        else if let d = n.as(ActorDeclSyntax.self) { scope = record(d.name.text, "actor") }
        else if let d = n.as(ExtensionDeclSyntax.self) { scope = record(d.extendedType.trimmedDescription, "extension") }
        else if let d = n.as(FunctionDeclSyntax.self) { _ = record(d.name.text + signature(d.signature.parameterClause), "func"); return }
        else if let d = n.as(InitializerDeclSyntax.self) { _ = record("init" + signature(d.signature.parameterClause), "init"); return }
        else if let d = n.as(TypeAliasDeclSyntax.self) { _ = record(d.name.text, "typealias"); return }
        else if let d = n.as(EnumCaseDeclSyntax.self) {
            for e in d.elements { _ = record(e.name.text, "case") }; return
        } else if let d = n.as(VariableDeclSyntax.self) {
            for b in d.bindings {
                if let p = b.pattern.as(IdentifierPatternSyntax.self) { _ = record(p.identifier.text, d.bindingSpecifier.text) }
            }; return
        } else if n.is(CodeBlockSyntax.self) || n.is(ExprSyntax.self) || n.is(StmtSyntax.self) { return }
        for child in n.children(viewMode: .sourceAccurate) { scan(child, scope) }
    }
    scan(Syntax(tree), "")
}
FileHandle.standardOutput.write(try JSONEncoder().encode(entries))
