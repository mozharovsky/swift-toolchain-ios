internal import SwiftDiagnostics
internal import SwiftIfConfig
import SwiftParser
import SwiftSyntax
import SwiftSyntaxMacroExpansion
import SwiftSyntaxMacros

/// Checks of the module names in the expansions of predicates and expressions for two targets.
///
/// The CMake check compiles this file into the module of the patched Foundation macros, so the
/// checks call the macros directly.
@main
struct TargetModuleTests {
    /// One expansion with the text that it must and must not contain.
    struct Check {
        /// The architecture of the program, from which the macro selects the module.
        let architecture: String

        /// The `#Predicate` or `#Expression` that the check expands.
        let source: String

        /// The texts that the expansion must contain, or its error message if the macro rejects it.
        let expected: [String]

        /// The names from the module of the other target, which the expansion must not contain.
        let excluded: [String]
    }

    /// A predicate with a typed parameter, which the macro rewrites, and a string comparison.
    static let search = """
    #Predicate<Item> { (item: Item) in item.name.localizedStandardContains("a") }
    """

    /// The expansions that depend on the target.
    static let checks = [
        Check(
            architecture: "arm64",
            source: search,
            expected: [
                "Foundation.Predicate<Item>(",
                "PredicateExpressions.Foundation::Variable<Item>",
                "PredicateExpressions.Foundation::build_KeyPath(",
                "PredicateExpressions.Foundation::build_localizedStandardContains(",
            ],
            excluded: ["FoundationEssentials"],
        ),
        Check(
            architecture: "wasm32",
            source: search,
            expected: [
                "FoundationEssentials.Predicate<Item>(",
                "PredicateExpressions.FoundationEssentials::Variable<Item>",
                "PredicateExpressions.FoundationEssentials::build_KeyPath(",
                "PredicateExpressions.build_localizedStandardContains(",
            ],
            excluded: ["Foundation::", "Foundation.Predicate"],
        ),
        Check(
            architecture: "arm64", source: "#Expression<Item, Int> { $0.count }",
            expected: [
                "Foundation.Expression<Item, Int>(",
                "PredicateExpressions.Foundation::build_KeyPath(",
            ],
            excluded: ["FoundationEssentials"],
        ),
        Check(
            architecture: "arm64", source: "#Predicate<Item> { other.evaluate($0) }",
            expected: ["PredicateExpressions.Foundation::build_evaluate("], excluded: [],
        ),
        Check(
            architecture: "wasm32", source: "#Predicate<Item> { other.evaluate($0) }",
            expected: ["The evaluate(_:) function is not supported in this predicate"],
            excluded: [],
        ),
    ]

    /// Runs the checks in order.
    ///
    /// - Throws: `CheckFailure` for the first expansion with a wrong name, or an error of `expand`.
    static func main() throws {
        for check in checks {
            let expansion = try expand(check.source, architecture: check.architecture)
            let missing = check.expected.filter { !expansion.contains($0) }
            let unexpected = check.excluded.filter { expansion.contains($0) }
            guard missing.isEmpty, unexpected.isEmpty else {
                throw CheckFailure(message: """
                \(check.source) for \(check.architecture) misses \(missing) and has \(unexpected).
                \(expansion)
                """)
            }
        }
    }

    /// Expands a macro expression for an architecture.
    ///
    /// - Parameters:
    ///   - source: A `#Predicate` or `#Expression` expression.
    ///   - architecture: The architecture in the build configuration.
    /// - Returns: The expansion, or the messages of its errors.
    /// - Throws: `CheckFailure` if the source is not a macro expression.
    static func expand(_ source: String, architecture: String) throws -> String {
        let file = Parser.parse(source: source)
        guard let node = file.statements.first?.item.as(MacroExpansionExprSyntax.self) else {
            throw CheckFailure(message: "\(source) is not a macro expression.")
        }
        let context = BasicMacroExpansionContext(
            sourceFiles: [file: .init(moduleName: "Fixture", fullFilePath: "Fixture.swift")],
            buildConfiguration: StaticBuildConfiguration(
                targetArchitectures: [architecture], languageVersion: VersionTuple(6),
                compilerVersion: VersionTuple(6, 4),
            ),
        )
        do {
            let expansion = node.macroName.text == "Predicate"
                ? try PredicateMacro.expansion(of: node, in: context)
                : try ExpressionMacro.expansion(of: node, in: context)
            return expansion.description
        } catch let error as DiagnosticsError {
            return error.diagnostics.map(\.message).joined(separator: "\n")
        }
    }
}

/// The reason that a check failed.
struct CheckFailure: Error {
    /// The expression with the wrong names in its expansion, or the source that is not a macro.
    let message: String
}
