import ArgumentParser
import Foundation
import ToolchainSupport

/// Prints the size of every framework in a release and fails if one is above its limit.
struct CheckLibrarySizesCommand: ParsableCommand {
    /// The command reads only the manifest, so a release needs no download of its archives.
    static let configuration = CommandConfiguration(commandName: "check-library-sizes")

    /// The manifest that packaging wrote or that a release contains.
    @Argument(help: "Path to the artifact manifest.")
    var manifest: String

    /// The limits that belong to the checked source revision.
    @Option(help: "Path to the size limits of the frameworks.")
    var limits = "LibrarySizeLimits.json"

    /// Prints all sizes before it reports the frameworks that are too large.
    ///
    /// - Throws: `ToolchainError` if a file is invalid or a framework is above its limit.
    mutating func run() throws(ToolchainError) {
        let release = try ArtifactManifest.load(from: URL(fileURLWithPath: manifest))
        let sizes = try LibrarySizeLimits.load(from: URL(fileURLWithPath: limits)).check(release)
        for size in sizes {
            let mark = size.exceedsLimit ? " is above its limit" : ""
            print("\(size.name) \(size.bytes) of \(size.limit) bytes\(mark)")
        }
        print("The frameworks have \(sizes.reduce(0) { $0 + $1.bytes }) bytes on a device.")
        let large = sizes.filter(\.exceedsLimit).map(\.name)
        guard large.isEmpty else {
            throw .invalidArtifact(
                "Reduce these frameworks or raise their limits: \(large.joined(separator: ", ")).",
            )
        }
    }
}
